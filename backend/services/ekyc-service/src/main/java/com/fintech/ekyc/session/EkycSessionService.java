package com.fintech.ekyc.session;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.domain.entity.EkycSessionEntity;
import com.fintech.ekyc.domain.repository.EkycSessionRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collections;
import java.util.HexFormat;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Quản lý phiên eKYC trên Redis (Lua script tiêu nonce nguyên tử chống Replay)
 * kết hợp lưu trạng thái phiên vào PostgreSQL ekyc_sessions.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class EkycSessionService {

    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    private static final DefaultRedisScript<List> CONSUME_SESSION_SCRIPT = new DefaultRedisScript<>(
            """
            local used = redis.call('HGET', KEYS[1], 'used')
            if not used then return redis.error_reply('NOT_FOUND') end
            if used == '1' then return redis.error_reply('REPLAY') end
            local stored = redis.call('HGET', KEYS[1], 'nonce')
            if not stored or stored ~= ARGV[1] then return redis.error_reply('NONCE_MISMATCH') end
            local uid = redis.call('HGET', KEYS[1], 'userId') or ''
            if ARGV[2] ~= '' and uid ~= ARGV[2] then return redis.error_reply('USER_MISMATCH') end
            local ch = redis.call('HGET', KEYS[1], 'challenges') or ''
            redis.call('HSET', KEYS[1], 'used', '1')
            return {uid, ch}
            """,
            List.class
    );

    private static final DefaultRedisScript<List> RECORD_FAILURE_SCRIPT = new DefaultRedisScript<>(
            """
            local failures = redis.call('INCR', KEYS[1])
            if failures == 1 then redis.call('EXPIRE', KEYS[1], 86400) end
            if failures >= 2 then
              local exponent = math.min(failures - 2, 5)
              local delay = math.min(2 ^ exponent, 30)
              redis.call('SET', KEYS[2], '1', 'EX', delay)
              return {failures, delay}
            end
            return {failures, 0}
            """,
            List.class
    );

    private final StringRedisTemplate redisTemplate;
    private final EkycSessionRepository sessionRepository;
    private final EkycProperties properties;

    // Fallback in-memory chỉ dùng khi allow-inmemory-session-fallback=true (dev/test)
    private final Map<String, MemSession> memSessions = new ConcurrentHashMap<>();
    private final Map<String, Integer> memFails = new ConcurrentHashMap<>();
    private final Map<String, Long> memBackoffUntil = new ConcurrentHashMap<>();

    public record CreatedSession(String sessionId, String nonce, String userId, List<String> challenges) {}

    public record ConsumedSession(String userId, List<String> challenges) {}

    private static final class MemSession {
        final String userId;
        final String nonce;
        final String challengesCsv;
        final Instant expiresAt;
        boolean used;

        MemSession(String userId, String nonce, String challengesCsv, Instant expiresAt) {
            this.userId = userId;
            this.nonce = nonce;
            this.challengesCsv = challengesCsv;
            this.expiresAt = expiresAt;
        }
    }

    public CreatedSession createSession(String userId, String purpose, String deviceId, List<String> challenges) {
        String sessionId = UUID.randomUUID().toString();
        byte[] nonceBytes = new byte[16];
        SECURE_RANDOM.nextBytes(nonceBytes);
        String nonce = Base64.getUrlEncoder().withoutPadding().encodeToString(nonceBytes);
        String challengesCsv = String.join(",", challenges);
        Instant expiresAt = Instant.now().plusSeconds(properties.getSessionTtlSeconds());

        boolean storedInRedis = false;
        try {
            String key = sessionKey(sessionId);
            redisTemplate.opsForHash().putAll(key, Map.of(
                    "userId", userId,
                    "nonce", nonce,
                    "used", "0",
                    "challenges", challengesCsv
            ));
            redisTemplate.expire(key, java.time.Duration.ofSeconds(properties.getSessionTtlSeconds()));
            storedInRedis = true;
        } catch (Exception e) {
            if (!properties.isAllowInmemorySessionFallback()) {
                throw new EkycSessionException("Dịch vụ lưu phiên bảo mật (Redis) hiện không khả dụng");
            }
            log.warn("Redis không khả dụng, dùng in-memory fallback (CHỈ DÙNG DEV/TEST): {}", e.getMessage());
        }

        if (!storedInRedis) {
            memSessions.put(sessionId, new MemSession(userId, nonce, challengesCsv, expiresAt));
        }

        sessionRepository.save(EkycSessionEntity.builder()
                .id(sessionId)
                .userId(userId)
                .purpose(purpose != null ? purpose : "EKYC_ONBOARDING")
                .status("INITIATED")
                .currentStep("SESSION_CREATED")
                .nonceHash(sha256Hex(nonce))
                .challengesCsv(challengesCsv)
                .deviceId(deviceId)
                .used(false)
                .expiresAt(expiresAt)
                .build());

        return new CreatedSession(sessionId, nonce, userId, challenges);
    }

    public ConsumedSession validateAndConsume(String sessionId, String nonce, String expectedUserId) {
        String uid;
        String challengesCsv;

        boolean handledByRedis = false;
        try {
            @SuppressWarnings("unchecked")
            List<Object> res = redisTemplate.execute(
                    CONSUME_SESSION_SCRIPT,
                    Collections.singletonList(sessionKey(sessionId)),
                    nonce,
                    expectedUserId != null ? expectedUserId : ""
            );
            handledByRedis = true;
            uid = res != null && !res.isEmpty() ? String.valueOf(res.get(0)) : "";
            challengesCsv = res != null && res.size() > 1 ? String.valueOf(res.get(1)) : "";
        } catch (Exception e) {
            String msg = collectExceptionMessages(e);
            if (msg.contains("REPLAY")) {
                throw new EkycSessionException("Phiên đã sử dụng — từ chối phát lại (replay)");
            }
            if (msg.contains("NONCE_MISMATCH")) {
                throw new EkycSessionException("Nonce không khớp phiên");
            }
            if (msg.contains("USER_MISMATCH")) {
                throw new EkycSessionException("Phiên eKYC không thuộc người dùng hiện tại");
            }
            if (msg.contains("NOT_FOUND")) {
                if (!properties.isAllowInmemorySessionFallback() || !memSessions.containsKey(sessionId)) {
                    throw new EkycSessionException("Phiên hết hạn hoặc không tồn tại");
                }
            } else if (!properties.isAllowInmemorySessionFallback()) {
                log.warn("Lỗi Redis khi validateAndConsume session {}: {}", sessionId, msg);
                throw new EkycSessionException("Dịch vụ lưu phiên bảo mật (Redis) hiện không khả dụng");
            }
            uid = "";
            challengesCsv = "";
        }

        if (!handledByRedis) {
            MemSession sess = memSessions.get(sessionId);
            if (sess == null || sess.expiresAt.isBefore(Instant.now())) {
                memSessions.remove(sessionId);
                throw new EkycSessionException("Phiên hết hạn hoặc không tồn tại");
            }
            synchronized (sess) {
                if (sess.used) {
                    throw new EkycSessionException("Phiên đã sử dụng — từ chối phát lại (replay)");
                }
                if (!sess.nonce.equals(nonce)) {
                    throw new EkycSessionException("Nonce không khớp phiên");
                }
                if (expectedUserId != null && !expectedUserId.isBlank() && !sess.userId.equals(expectedUserId)) {
                    throw new EkycSessionException("Phiên eKYC không thuộc người dùng hiện tại");
                }
                sess.used = true;
            }
            uid = sess.userId;
            challengesCsv = sess.challengesCsv;
        }

        sessionRepository.findById(sessionId).ifPresent(entity -> {
            entity.setUsed(true);
            entity.setStatus("PROCESSING");
            entity.setCurrentStep("PAYLOAD_CONSUMED");
            sessionRepository.save(entity);
        });

        List<String> challenges = Arrays.stream(challengesCsv.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .toList();
        return new ConsumedSession(uid, challenges);
    }

    /**
     * Kiểm tra phiên tồn tại, chưa hết hạn, chưa bị tiêu thụ và thuộc đúng `expectedUserId`
     * nhưng KHÔNG đánh dấu `used=1` (dùng cho các bước trung gian như OCR trước khi `/verify`).
     */
    public void validateSessionOwnership(String sessionId, String expectedUserId) {
        if (sessionId == null || sessionId.isBlank()) {
            throw new EkycSessionException("Thiếu sessionId");
        }
        if (expectedUserId == null || expectedUserId.isBlank()) {
            throw new EkycSessionException("Thiếu định danh người dùng cho phiên eKYC");
        }

        boolean checkedInRedis = false;
        try {
            String key = sessionKey(sessionId);
            Object usedObj = redisTemplate.opsForHash().get(key, "used");
            if (usedObj != null) {
                checkedInRedis = true;
                if ("1".equals(String.valueOf(usedObj))) {
                    throw new EkycSessionException("Phiên đã sử dụng — từ chối thao tác bổ sung");
                }
                Object uidObj = redisTemplate.opsForHash().get(key, "userId");
                String uid = uidObj != null ? String.valueOf(uidObj) : "";
                if (!expectedUserId.equals(uid)) {
                    throw new EkycSessionException("Phiên eKYC không thuộc người dùng hiện tại");
                }
            } else if (!properties.isAllowInmemorySessionFallback()) {
                throw new EkycSessionException("Phiên hết hạn hoặc không tồn tại");
            }
        } catch (EkycSessionException e) {
            throw e;
        } catch (Exception e) {
            if (!properties.isAllowInmemorySessionFallback()) {
                throw new EkycSessionException("Dịch vụ lưu phiên bảo mật (Redis) hiện không khả dụng");
            }
        }

        if (!checkedInRedis) {
            MemSession sess = memSessions.get(sessionId);
            if (sess == null || sess.expiresAt.isBefore(Instant.now())) {
                memSessions.remove(sessionId);
                throw new EkycSessionException("Phiên hết hạn hoặc không tồn tại");
            }
            synchronized (sess) {
                if (sess.used) {
                    throw new EkycSessionException("Phiên đã sử dụng — từ chối thao tác bổ sung");
                }
                if (!sess.userId.equals(expectedUserId)) {
                    throw new EkycSessionException("Phiên eKYC không thuộc người dùng hiện tại");
                }
            }
        }
    }

    public void checkRateLimit(String userId) {
        if (userId == null || userId.isBlank()) {
            return;
        }
        try {
            Long ttl = redisTemplate.getExpire(backoffKey(userId));
            if (ttl != null && ttl > 0) {
                throw new EkycRateLimitException(ttl.intValue());
            }
            return;
        } catch (EkycRateLimitException e) {
            throw e;
        } catch (Exception e) {
            if (!properties.isAllowInmemorySessionFallback()) {
                return;
            }
        }
        Long until = memBackoffUntil.get(userId);
        if (until != null) {
            long remMs = until - System.currentTimeMillis();
            if (remMs > 0) {
                throw new EkycRateLimitException((int) Math.ceil(remMs / 1000.0));
            }
        }
    }

    public void recordFailure(String userId) {
        if (userId == null || userId.isBlank()) {
            return;
        }
        try {
            redisTemplate.execute(
                    RECORD_FAILURE_SCRIPT,
                    List.of(failCountKey(userId), backoffKey(userId))
            );
            return;
        } catch (Exception e) {
            if (!properties.isAllowInmemorySessionFallback()) {
                return;
            }
        }
        int fails = memFails.merge(userId, 1, Integer::sum);
        if (fails >= 2) {
            int delay = Math.min(1 << Math.min(fails - 2, 5), 30);
            memBackoffUntil.put(userId, System.currentTimeMillis() + delay * 1000L);
        }
    }

    public void resetFailure(String userId) {
        if (userId == null || userId.isBlank()) {
            return;
        }
        try {
            redisTemplate.delete(List.of(failCountKey(userId), backoffKey(userId)));
        } catch (Exception ignored) {
        }
        memFails.remove(userId);
        memBackoffUntil.remove(userId);
    }

    public boolean isRedisHealthy() {
        try {
            var conn = redisTemplate.getConnectionFactory();
            if (conn == null) return false;
            String pong = conn.getConnection().ping();
            return "PONG".equalsIgnoreCase(pong);
        } catch (Exception e) {
            return false;
        }
    }

    public void updateSessionOutcome(String sessionId, String status, String step) {
        sessionRepository.findById(sessionId).ifPresent(entity -> {
            entity.setStatus(status);
            entity.setCurrentStep(step);
            sessionRepository.save(entity);
        });
    }

    private static String sessionKey(String sessionId) {
        return "ekyc:session:" + sessionId;
    }

    private static String failCountKey(String userId) {
        return "ekyc:fail_count:" + userId;
    }

    private static String backoffKey(String userId) {
        return "ekyc:backoff:" + userId;
    }

    private static String collectExceptionMessages(Throwable ex) {
        StringBuilder sb = new StringBuilder();
        Throwable cur = ex;
        int depth = 0;
        while (cur != null && depth < 10) {
            if (cur.getMessage() != null) {
                sb.append(cur.getMessage()).append(' ');
            }
            cur = cur.getCause();
            depth++;
        }
        return sb.toString();
    }

    public static String sha256Hex(String input) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(input.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (Exception e) {
            return "";
        }
    }
}
