package com.fintech.gateway;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.JwtParser;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.core.io.buffer.DataBuffer;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.server.reactive.ServerHttpRequest;
import org.springframework.http.server.reactive.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.util.List;

/**
 * Global filter xác thực JWT tập trung tại API Gateway (Giai đoạn 3 kiến trúc).
 *
 * Trách nhiệm:
 *  1. Bắt buộc携带 Authorization: Bearer <JWT> trên mọi route /api/v1/**.
 *  2. Kiểm tra chữ ký JWT (HMAC-SHA với secret chung Identity Service).
 *  3. Chỉ chấp nhận token type = ACCESS.
 *  4. Tra cứu Redis blacklist: identity:blacklist:{jti|token-hash} (vừa logout).
 *  5. Inject header tin cậy xuống downstream microservices:
 *       X-User-Id, X-User-Phone, X-User-Kyc-Tier, X-User-Role
 *  6. Strip mọi header X-User-* giả mạo từ client trước khi xử lý.
 *
 * Downstream services KHÔNG parse JWT - chỉ đọc header X-User-Id.
 */
@Component
public class JwtAuthenticationFilter implements GlobalFilter, Ordered {

    private static final Logger log = LoggerFactory.getLogger(JwtAuthenticationFilter.class);

    public static final String HEADER_USER_ID = "X-User-Id";
    public static final String HEADER_USER_PHONE = "X-User-Phone";
    public static final String HEADER_USER_KYC_TIER = "X-User-Kyc-Tier";
    public static final String HEADER_USER_ROLE = "X-User-Role";
    public static final String HEADER_USER_ROLES = "X-User-Roles";
    public static final String HEADER_BRANCH_ID = "X-Branch-Id";

    private static final String BLACKLIST_KEY_PREFIX = "identity:blacklist:";
    private static final String TOKEN_TYPE_ACCESS = "ACCESS";
    private static final String DEFAULT_KYC_TIER = "VERIFIED";
    private static final String DEFAULT_ROLE = "ROLE_USER";

    /** Các route được phép truy cập không cần JWT (health, auth login/register/otp/forgot-password...). */
    private static final List<String> PUBLIC_PATH_PREFIXES = List.of(
            "/api/v1/auth/login",
            "/api/v1/auth/register",
            "/api/v1/auth/refresh",
            "/api/v1/auth/logout",
            "/api/v1/auth/otp/",
            "/api/v1/auth/forgot-password",
            "/api/v1/auth/reset-password",
            "/api/v1/support/faq",
            "/api/v1/legal/terms",
            "/api/v1/banks",
            "/api/v1/payments/banks",
            "/api/v1/savings/products",
            "/api/v1/loans/products",
            "/api/v1/fx/rates",
            "/api/v1/lifestyle/products",
            "/api/v1/lifestyle/providers",
            "/api/v1/lifestyle/flights/deals",
            "/api/v1/lifestyle/telco/packages",
            "/api/v1/lifestyle/webhooks/",
            "/api/v1/vas/products",
            "/api/v1/vas/providers",
            "/api/v1/vas/flights/deals",
            "/api/v1/vas/telco/packages",
            "/api/v1/vas/webhooks/",
            "/api/v1/config/limits",
            "/api/v1/lottery/results",
            "/api/v1/notifications/public",
            "/api/v1/ekyc/ai/health",
            "/api/v1/chat/health",
            "/actuator/health",
            "/fallback/",
            "/ws/",
            "/ws-native/",
            "/ws-chat/",
            "/socket/"
    );

    /** Các endpoint nội bộ service-to-service: tuyệt đối chặn gọi từ ngoài qua API Gateway. */
    private static final List<String> INTERNAL_ONLY_PATH_PREFIXES = List.of(
            "/api/v1/kyc/internal/",
            "/api/v1/ekyc/internal/",
            "/internal/v1/",
            "/api/v1/security/internal/",
            "/api/v1/internal/users/",
            "/api/v1/internal/payments/"
    );

    private final SecretKey secretKey;
    private final JwtParser jwtParser;
    private final ReactiveStringRedisTemplate redisTemplate;
    // L1 Cache: lưu tạm kết quả xác thực JWT + blacklist check trong 10 giây (không vượt quá exp của token)
    private final java.util.Map<String, CachedTokenAuth> validTokenL1Cache = new java.util.concurrent.ConcurrentHashMap<>();

    private record CachedTokenAuth(
            String userId,
            String phone,
            String kycTier,
            String role,
            String userRoles,
            String branchId,
            String blacklistKey,
            long cacheExpiresAtMs) {}

    public JwtAuthenticationFilter(
            @Value("${wallet.jwt.secret:}") String secret,
            ReactiveStringRedisTemplate redisTemplate) {
        this.secretKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.jwtParser = Jwts.parser().verifyWith(this.secretKey).build();
        this.redisTemplate = redisTemplate;
    }

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        ServerHttpRequest request = exchange.getRequest();
        String rawPath = request.getURI().getRawPath();
        String path = org.springframework.util.StringUtils.cleanPath(rawPath != null ? rawPath : request.getURI().getPath());

        // Bước 0: Strip header X-User-* giả mạo từ client (chống spoofing)
        ServerHttpRequest sanitizedRequest = request.mutate()
                .headers(headers -> {
                    headers.remove(HEADER_USER_ID);
                    headers.remove(HEADER_USER_PHONE);
                    headers.remove(HEADER_USER_KYC_TIER);
                    headers.remove(HEADER_USER_ROLE);
                    headers.remove(HEADER_USER_ROLES);
                    headers.remove(HEADER_BRANCH_ID);
                    headers.remove("X-Ekyc-Gateway-Key");
                })
                .build();

        if (isInternalOnlyPath(path)) {
            log.warn("Gateway blocked external access to internal path={}", path);
            return forbidden(exchange, "Internal endpoint cannot be accessed via API Gateway");
        }

        if (isPublicRequest(request, path)) {
            if ("/api/v1/auth/logout".equals(path)) {
                String logoutToken = extractBearerToken(sanitizedRequest);
                if (logoutToken != null) {
                    validTokenL1Cache.remove(logoutToken);
                }
            }
            return chain.filter(exchange.mutate().request(sanitizedRequest).build());
        }

        String bearerToken = extractBearerToken(sanitizedRequest);
        if (bearerToken == null) {
            // Hỗ trợ Trợ lý AI CSKH 24/7 cho khách vãng lai / chưa đăng nhập (chặn /api/v1/chat/admin/**)
            if (isAnonymousChatPath(path)) {
                return chain.filter(exchange.mutate().request(sanitizedRequest).build());
            }
            return unauthorized(exchange, "Missing Authorization: Bearer <JWT>");
        }

        // Fast path L1 Cache: tránh parse/verify HMAC + tra Redis lặp lại trong cửa sổ 10s
        long now = System.currentTimeMillis();
        CachedTokenAuth cachedAuth = validTokenL1Cache.get(bearerToken);
        if (cachedAuth != null && cachedAuth.cacheExpiresAtMs() > now) {
            return forwardAuthenticatedRequest(
                    exchange, chain, sanitizedRequest,
                    cachedAuth.userId(), cachedAuth.phone(), cachedAuth.kycTier(),
                    cachedAuth.role(), cachedAuth.userRoles(), cachedAuth.branchId(), path);
        }

        // Bước 1: Kiểm tra chữ ký + hạn sử dụng + type = ACCESS (dùng JwtParser tái sử dụng)
        Claims claims;
        try {
            claims = jwtParser.parseSignedClaims(bearerToken).getPayload();
        } catch (JwtException | IllegalArgumentException e) {
            if (isAnonymousChatPath(path)) {
                log.info("Gateway JWT invalid on chat path -> allowing as guest: {}", e.getMessage());
                return chain.filter(exchange.mutate().request(sanitizedRequest).build());
            }
            log.warn("Gateway JWT invalid: {}", e.getMessage());
            return unauthorized(exchange, "Invalid or expired JWT");
        }

        String tokenType = claims.get("type", String.class);
        if (!TOKEN_TYPE_ACCESS.equals(tokenType)) {
            return unauthorized(exchange, "Token type must be ACCESS");
        }

        String userId = claims.getSubject();
        if (userId == null || userId.isBlank()) {
            return unauthorized(exchange, "JWT missing subject (user id)");
        }

        String phone = claims.get("phone", String.class);
        String kycTier = claims.get("kycTier", String.class);
        String role = claims.get("role", String.class);
        Object rolesClaim = claims.get("roles");
        String userRoles;
        if (rolesClaim instanceof List<?> list) {
            userRoles = String.join(",", list.stream().map(Object::toString).toList());
        } else if (rolesClaim instanceof String str && !str.isBlank()) {
            userRoles = str;
        } else {
            userRoles = role != null ? role : DEFAULT_ROLE;
        }
        if (role == null) {
            role = userRoles;
        }

        String branchIdClaim = claims.get("branchId", String.class);
        if (branchIdClaim == null) {
            branchIdClaim = claims.get("branch_id", String.class);
        }

        String jti = claims.getId();
        // Fallback: hash token nếu không có jti (tương thích token phát hành trước Giai đoạn 3)
        String blacklistKey = BLACKLIST_KEY_PREFIX + (jti != null ? jti : Integer.toHexString(bearerToken.hashCode()));

        String finalRole = role;
        String finalBranchIdClaim = branchIdClaim;
        String finalUserRoles = userRoles;
        long tokenExpMs = claims.getExpiration() != null ? claims.getExpiration().getTime() : (now + 10_000L);
        long cacheUntilMs = Math.min(now + 10_000L, tokenExpMs);

        // Bước 2: Kiểm tra Redis blacklist (token vừa logout) - fail-closed nếu Redis lỗi
        return redisTemplate.hasKey(blacklistKey)
                .defaultIfEmpty(Boolean.FALSE)
                .onErrorResume(e -> {
                    log.error("Redis blacklist check failed, rejecting request: {}", e.getMessage());
                    return Mono.just(Boolean.TRUE); // fail-closed: coi như blacklisted
                })
                .flatMap(isBlacklisted -> {
                    if (Boolean.TRUE.equals(isBlacklisted)) {
                        validTokenL1Cache.remove(bearerToken);
                        log.warn("Gateway rejected blacklisted token for user {}", userId);
                        return unauthorized(exchange, "Token has been revoked (logout)");
                    }

                    // Lưu L1 cache tối đa 10 giây (và không quá thời hạn token) cho token hợp lệ
                    if (cacheUntilMs > now) {
                        if (validTokenL1Cache.size() >= 10_000) {
                            validTokenL1Cache.clear();
                        }
                        validTokenL1Cache.put(bearerToken, new CachedTokenAuth(
                                userId, phone, kycTier, finalRole, finalUserRoles, finalBranchIdClaim,
                                blacklistKey, cacheUntilMs));
                    }

                    // Bước 3: Inject header tin cậy xuống downstream microservices
                    return forwardAuthenticatedRequest(exchange, chain, sanitizedRequest, userId, phone, kycTier, finalRole, finalUserRoles, finalBranchIdClaim, path);
                });
    }

    private Mono<Void> forwardAuthenticatedRequest(ServerWebExchange exchange, GatewayFilterChain chain,
                                                   ServerHttpRequest sanitizedRequest, String userId,
                                                   String phone, String kycTier, String finalRole,
                                                   String userRoles, String finalBranchIdClaim, String path) {
        if (isChatbotAdminPath(path) && !hasManagerOrAdminRole(finalRole, userRoles)) {
            log.warn("Gateway blocked non-manager/admin user={} roles={} path={}", userId, userRoles, path);
            return forbidden(exchange, "Manager or Admin role required for chatbot admin operations");
        }

        var requestMutator = sanitizedRequest.mutate()
                .header(HEADER_USER_ID, userId)
                .header(HEADER_USER_PHONE, phone != null ? phone : "")
                .header(HEADER_USER_KYC_TIER, kycTier != null ? kycTier : DEFAULT_KYC_TIER)
                .header(HEADER_USER_ROLE, finalRole)
                .header(HEADER_USER_ROLES, userRoles);

        if (finalBranchIdClaim != null && !finalBranchIdClaim.isBlank()) {
            requestMutator.header(HEADER_BRANCH_ID, finalBranchIdClaim);
        }

        ServerHttpRequest authenticatedRequest = requestMutator.build();
        log.debug("Gateway authenticated user={} path={} -> injecting trusted headers", userId, path);
        return chain.filter(exchange.mutate().request(authenticatedRequest).build());
    }

    private boolean isPublicRequest(ServerHttpRequest request, String path) {
        if (isPublicPath(path)) {
            return true;
        }
        return HttpMethod.GET.equals(request.getMethod())
                && path != null
                && path.startsWith("/api/v1/promotions/media/");
    }

    private boolean isPublicPath(String rawPath) {
        if (rawPath == null) return false;
        String path = org.springframework.util.StringUtils.cleanPath(rawPath);
        for (String prefix : PUBLIC_PATH_PREFIXES) {
            if (prefix.endsWith("/")) {
                if (path.startsWith(prefix) || path.equals(prefix.substring(0, prefix.length() - 1))) {
                    return true;
                }
            } else {
                if (path.equals(prefix) || path.equals(prefix + "/")) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean isInternalOnlyPath(String rawPath) {
        if (rawPath == null) return false;
        String path = org.springframework.util.StringUtils.cleanPath(rawPath);
        for (String prefix : INTERNAL_ONLY_PATH_PREFIXES) {
            if (path.startsWith(prefix) || path.equals(prefix.substring(0, prefix.length() - 1))) {
                return true;
            }
        }
        return false;
    }

    private static boolean isChatbotAdminPath(String path) {
        return path != null && (path.equals("/api/v1/chat/admin") || path.startsWith("/api/v1/chat/admin/"));
    }

    private static boolean isAnonymousChatPath(String path) {
        if (path == null || isChatbotAdminPath(path)) {
            return false;
        }
        return path.equals("/api/v1/chat") || path.startsWith("/api/v1/chat/");
    }

    private static boolean hasManagerOrAdminRole(String role, String userRoles) {
        String combined = ((role != null ? role : "") + "," + (userRoles != null ? userRoles : "")).toUpperCase();
        for (String token : combined.split(",")) {
            String trimmed = token.trim();
            if ("ROLE_MANAGER".equals(trimmed)
                    || "MANAGER".equals(trimmed)
                    || "ROLE_ADMIN".equals(trimmed)
                    || "ADMIN".equals(trimmed)) {
                return true;
            }
        }
        return false;
    }

    private String extractBearerToken(ServerHttpRequest request) {
        String header = request.getHeaders().getFirst(HttpHeaders.AUTHORIZATION);
        if (header != null && header.startsWith("Bearer ")) {
            return header.substring(7);
        }
        return null;
    }

    private Mono<Void> unauthorized(ServerWebExchange exchange, String message) {
        return errorResponse(exchange, 401, "UNAUTHORIZED", message);
    }

    private Mono<Void> forbidden(ServerWebExchange exchange, String message) {
        return errorResponse(exchange, 403, "FORBIDDEN", message);
    }

    private Mono<Void> errorResponse(ServerWebExchange exchange, int status, String code, String message) {
        ServerHttpResponse response = exchange.getResponse();
        response.setStatusCode(HttpStatusCode.valueOf(status));
        response.getHeaders().set("Content-Type", "application/json;charset=UTF-8");
        String body = "{\"success\":false,\"error\":\"" + code + "\",\"message\":\"" + message + "\"}";
        DataBuffer buffer = response.bufferFactory().wrap(body.getBytes(StandardCharsets.UTF_8));
        return response.writeWith(Mono.just(buffer));
    }

    @Override
    public int getOrder() {
        // Chạy trước RouteToRequestUrlFilter (order 10000)
        return -100;
    }
}
