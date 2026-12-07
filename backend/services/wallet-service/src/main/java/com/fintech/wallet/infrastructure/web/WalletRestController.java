package com.fintech.wallet.infrastructure.web;

import com.fintech.wallet.domain.model.Money;
import com.fintech.wallet.domain.model.Wallet;
import com.fintech.wallet.domain.model.WalletStatus;
import com.fintech.wallet.domain.port.out.WalletPersistencePort;
import com.fintech.wallet.application.service.WalletAccountClosureService;
import com.fintech.wallet.infrastructure.kafka.WalletBalanceChangedKafkaProducer;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestClient;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.nio.charset.StandardCharsets;
import javax.crypto.SecretKey;
import java.math.BigDecimal;

/**
 * REST adapter cho Mobile (chỉ đọc thông tin ví).
 * Các API ghi (transfer/deposit/withdraw) đi qua payment-service để giữ nguyên saga.
 *
 * Gateway inject header tin cậy X-User-Id; controller không tự parse JWT.
 */
@RestController
@RequestMapping("/api/v1/wallets")
public class WalletRestController {

    private static final Logger log = LoggerFactory.getLogger(WalletRestController.class);

    private final WalletPersistencePort walletPersistencePort;
    private final WalletAccountClosureService walletAccountClosureService;
    private final RestClient identityClient;
    private final RestClient ekycClient;
    private final WalletBalanceChangedKafkaProducer walletKafkaProducer;
    private final StringRedisTemplate redisTemplate;
    private final SecretKey jwtSecretKey;
    private final String internalApiKey;
    private final java.util.Map<String, CachedIdentity> identityCache = new java.util.concurrent.ConcurrentHashMap<>();

    private record CachedIdentity(Map<String, Object> data, long expiresAtMs) {}

    public WalletRestController(WalletPersistencePort walletPersistencePort,
                                WalletAccountClosureService walletAccountClosureService,
                                @Value("${identity.service.url:http://localhost:8081}") String identityServiceUrl,
                                @Value("${ekyc.service.url:http://localhost:8091}") String ekycServiceUrl,
                                @Value("${ekyc.internal.api.key:}") String internalApiKey,
                                @Value("${wallet.jwt.secret:}") String jwtSecret,
                                StringRedisTemplate redisTemplate,
                                @Autowired(required = false) WalletBalanceChangedKafkaProducer walletKafkaProducer) {
        this.walletPersistencePort = walletPersistencePort;
        this.walletAccountClosureService = walletAccountClosureService;
        this.internalApiKey = internalApiKey;
        var httpClient = java.net.http.HttpClient.newBuilder()
                .connectTimeout(java.time.Duration.ofSeconds(2))
                .build();
        var requestFactory = new org.springframework.http.client.JdkClientHttpRequestFactory(httpClient);
        requestFactory.setReadTimeout(java.time.Duration.ofSeconds(5));
        this.identityClient = RestClient.builder().baseUrl(identityServiceUrl)
                .requestFactory(requestFactory)
                .defaultHeader("X-Internal-Key", internalApiKey).build();
        this.ekycClient = RestClient.builder().baseUrl(ekycServiceUrl)
                .requestFactory(requestFactory)
                .defaultHeader("X-Internal-Key", internalApiKey).build();
        this.walletKafkaProducer = walletKafkaProducer;
        this.redisTemplate = redisTemplate;
        this.jwtSecretKey = Keys.hmacShaKeyFor(jwtSecret.getBytes(StandardCharsets.UTF_8));
    }

    @GetMapping("/me")
    public ResponseEntity<Map<String, Object>> myWallet(
            @RequestHeader(value = "X-User-Id", required = false) String userId) {
        if (userId == null || userId.isBlank()) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                    .body(error("Missing trusted header X-User-Id"));
        }
        return walletPersistencePort.findWalletByOwnerId(userId)
                .map(wallet -> ResponseEntity.ok(ok("Wallet retrieved", walletData(wallet))))
                .orElseGet(() -> ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(error("Không tìm thấy ví cho người dùng: " + userId)));
    }

    /**
     * Cập nhật hạn mức giao dịch của ví (hỗ trợ đặt hạn mức > 100 triệu VND theo hạng KYC).
     * PUT /api/v1/wallets/me/limits
     */
    @PutMapping("/me/limits")
    public ResponseEntity<Map<String, Object>> updateMyLimits(
            @RequestHeader(value = "X-User-Id", required = false) String userId,
            @RequestBody(required = false) Map<String, Object> body) {
        if (userId == null || userId.isBlank()) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                    .body(error("Missing trusted header X-User-Id"));
        }
        Optional<Wallet> walletOpt = walletPersistencePort.findWalletByOwnerId(userId.trim());
        if (walletOpt.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(error("Không tìm thấy ví cho người dùng: " + userId));
        }
        if (body == null || body.isEmpty()) {
            return ResponseEntity.badRequest().body(error("Thiếu dữ liệu hạn mức cần cập nhật"));
        }

        // Xác định trần hạn mức theo hạng KYC (chuẩn ngân hàng)
        Map<String, Object> identity = lookupIdentity("id", userId.trim());
        String kycTier = identity != null && identity.get("kycTier") != null
                ? identity.get("kycTier").toString().toUpperCase(java.util.Locale.ROOT)
                : "VERIFIED";

        long tierMaxDaily;
        long tierMaxPerTx;
        switch (kycTier) {
            case "VIP", "ENTERPRISE", "PREMIER" -> {
                tierMaxDaily = 2_000_000_000L; // 2 tỷ VND/ngày
                tierMaxPerTx = 500_000_000L;   // 500 triệu VND/giao dịch
            }
            case "BASIC", "UNVERIFIED" -> {
                tierMaxDaily = 20_000_000L;    // 20 triệu VND/ngày
                tierMaxPerTx = 5_000_000L;     // 5 triệu VND/giao dịch
            }
            default -> {
                // VERIFIED (đã eKYC CCCD Chip)
                tierMaxDaily = 500_000_000L;   // 500 triệu VND/ngày (> 100 triệu)
                tierMaxPerTx = 500_000_000L;   // 500 triệu VND/giao dịch
            }
        }

        Wallet wallet = walletOpt.get();
        final long minLimit = 1_000_000L;

        Long newDailyLimit = parseOptionalLong(body.get("dailyLimit"));
        Long newMaxPerTx = parseOptionalLong(body.get("maxPerTransaction"));
        Long newEcomLimit = parseOptionalLong(body.get("ecomDailyLimit"));
        Long newAtmLimit = parseOptionalLong(body.get("atmDailyLimit"));

        if (newDailyLimit != null) {
            if (newDailyLimit < minLimit || newDailyLimit > tierMaxDaily) {
                return ResponseEntity.badRequest().body(error(
                        "Hạn mức ngày phải trong khoảng [" + minLimit + " - " + tierMaxDaily + "] VND cho hạng " + kycTier));
            }
            wallet.setDailyLimit(newDailyLimit);
        }
        if (newMaxPerTx != null) {
            long effectiveDaily = newDailyLimit != null ? newDailyLimit
                    : (wallet.getDailyLimit() != null ? wallet.getDailyLimit() : tierMaxDaily);
            if (newMaxPerTx < minLimit || newMaxPerTx > tierMaxPerTx) {
                return ResponseEntity.badRequest().body(error(
                        "Hạn mức mỗi giao dịch phải trong khoảng [" + minLimit + " - " + tierMaxPerTx + "] VND cho hạng " + kycTier));
            }
            if (newMaxPerTx > effectiveDaily) {
                return ResponseEntity.badRequest().body(error(
                        "Hạn mức mỗi giao dịch không được vượt quá hạn mức ngày (" + effectiveDaily + " VND)"));
            }
            wallet.setMaxPerTransaction(newMaxPerTx);
        }
        if (newEcomLimit != null) {
            if (newEcomLimit < minLimit || newEcomLimit > tierMaxDaily) {
                return ResponseEntity.badRequest().body(error(
                        "Hạn mức thanh toán trực tuyến phải trong khoảng [" + minLimit + " - " + tierMaxDaily + "] VND"));
            }
            wallet.setEcomDailyLimit(newEcomLimit);
        }
        if (newAtmLimit != null) {
            if (newAtmLimit < minLimit || newAtmLimit > tierMaxDaily) {
                return ResponseEntity.badRequest().body(error(
                        "Hạn mức rút tiền ATM phải trong khoảng [" + minLimit + " - " + tierMaxDaily + "] VND"));
            }
            wallet.setAtmDailyLimit(newAtmLimit);
        }

        Wallet saved = walletPersistencePort.saveWallet(wallet);
        Map<String, Object> data = walletData(saved);
        data.put("kycTier", kycTier);
        data.put("tierMaxDaily", tierMaxDaily);
        data.put("tierMaxPerTransaction", tierMaxPerTx);
        log.info("User {} updated wallet limits: dailyLimit={}, maxPerTx={}, ecom={}, atm={}",
                userId, saved.getDailyLimit(), saved.getMaxPerTransaction(), saved.getEcomDailyLimit(), saved.getAtmDailyLimit());
        return ResponseEntity.ok(ok("Cập nhật hạn mức giao dịch thành công", data));
    }

    private Long parseOptionalLong(Object val) {
        if (val == null) return null;
        if (val instanceof Number n) return n.longValue();
        try {
            return Long.parseLong(val.toString().trim());
        } catch (NumberFormatException e) {
            return -1L;
        }
    }

    @GetMapping("/{walletId}")
    public ResponseEntity<Map<String, Object>> walletDetail(@PathVariable String walletId) {
        return walletPersistencePort.findWalletById(walletId)
                .map(wallet -> ResponseEntity.ok(ok("Wallet retrieved", walletData(wallet))))
                .orElseGet(() -> ResponseEntity.status(HttpStatus.NOT_FOUND)
                        .body(error("Không tìm thấy ví: " + walletId)));
    }

    /**
     * Tra cứu người nhận trước khi chuyển tiền / nộp tiền quầy.
     * Hỗ trợ walletId, phoneNumber, citizenId (CCCD/CMND) hoặc alias.
     */
    @GetMapping("/recipient-info")
    public ResponseEntity<Map<String, Object>> recipientInfo(
            @RequestParam(required = false) String walletId,
            @RequestParam(required = false) String phoneNumber,
            @RequestParam(required = false) String citizenId,
            @RequestParam(required = false) String alias) {

        Optional<Wallet> wallet = Optional.empty();
        Map<String, Object> identity = null;

        if (walletId != null && !walletId.isBlank()) {
            String trimmedId = walletId.trim();
            wallet = walletPersistencePort.findWalletById(trimmedId)
                    .or(() -> walletPersistencePort.findWalletByOwnerId(trimmedId));
        } else if (citizenId != null && !citizenId.isBlank()) {
            identity = lookupIdentityByCitizenId(citizenId.trim());
            String ownerId = identity != null ? asString(identity.get("id")) : null;
            if (ownerId != null) {
                wallet = walletPersistencePort.findWalletByOwnerId(ownerId);
            }
        } else if (alias != null && !alias.isBlank()) {
            identity = lookupIdentity("phone", alias.trim().toUpperCase());
            String ownerId = identity != null ? asString(identity.get("id")) : null;
            if (ownerId != null) {
                wallet = walletPersistencePort.findWalletByOwnerId(ownerId);
            }
        } else if (phoneNumber != null && !phoneNumber.isBlank()) {
            String cleanPhone = normalizePhone(phoneNumber);
            identity = lookupIdentity("phone", cleanPhone);
            if (identity == null && !cleanPhone.equals(phoneNumber.trim())) {
                identity = lookupIdentity("phone", phoneNumber.trim());
            }
            String ownerId = identity != null ? asString(identity.get("id")) : null;
            if (ownerId != null) {
                wallet = walletPersistencePort.findWalletByOwnerId(ownerId);
            }
        } else {
            return ResponseEntity.badRequest().body(error("Cần truyền walletId, phoneNumber, citizenId hoặc alias"));
        }

        if (wallet.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(error("Không tìm thấy ví người nhận"));
        }

        Wallet w = wallet.get();
        if (identity == null) {
            identity = lookupIdentity("id", w.getOwnerId());
        }

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("walletId", w.getId());
        data.put("ownerId", w.getOwnerId());
        data.put("fullName", identity != null ? identity.get("fullName") : null);
        data.put("phoneNumber", identity != null ? identity.get("phoneNumber") : null);
        data.put("citizenId", identity != null ? identity.get("citizenId") : null);
        data.put("kycTier", identity != null ? identity.get("kycTier") : null);
        data.put("balance", w.getBalance().getAmount());
        data.put("currency", w.getBalance().getCurrency());
        data.put("status", w.getStatus() != null ? w.getStatus().name() : "ACTIVE");
        data.put("accountNumber", w.getId());
        return ResponseEntity.ok(ok("Recipient info retrieved", data));
    }

    /** Mobile hiển thị phí trước khi chuyển; saga hiện chưa thu phí nên trả 0. */
    @GetMapping("/fees/estimate")
    public ResponseEntity<Map<String, Object>> estimateFee(
            @RequestParam(required = false) String type,
            @RequestParam(defaultValue = "0") double amount,
            @RequestParam(defaultValue = "VND") String currency) {
        long roundedAmount = Math.round(amount);
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("type", type != null ? type : "TRANSFER");
        data.put("amount", roundedAmount);
        data.put("feeAmount", 0);
        data.put("totalAmount", roundedAmount);
        data.put("currency", currency);
        return ResponseEntity.ok(ok("Fee estimated", data));
    }

    /**
     * Tra cứu & Lọc danh mục tài khoản khách hàng dành cho Admin / Giám đốc:
     * - keyword: Lọc theo SĐT, Tên khách hàng, Mã ví/Số tài khoản, Số CCCD/CMND
     * - status: ALL, ACTIVE, BLOCKED, LOCKED
     * - minBalance / maxBalance: Khoảng số dư ví
     */
    @GetMapping("/admin/accounts")
    public ResponseEntity<Map<String, Object>> searchAccountsForAdmin(
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) Double minBalance,
            @RequestParam(required = false) Double maxBalance) {

        List<Wallet> allWallets = walletPersistencePort.findAllWallets();
        List<Map<String, Object>> result = new ArrayList<>();

        String kw = keyword != null ? keyword.trim().toLowerCase() : null;
        String filterStatus = status != null && !"ALL".equalsIgnoreCase(status.trim()) ? status.trim().toUpperCase() : null;

        // Nếu keyword giống CCCD/CMND (9-12 chữ số, bao gồm CCCD bắt đầu bằng 0 như 079...), tra cứu trực tiếp qua identity-service
        String cccdOwnerId = null;
        if (kw != null && kw.matches("^[0-9]{9,12}$")) {
            Map<String, Object> cccdIdentity = lookupIdentityByCitizenId(kw);
            if (cccdIdentity != null && cccdIdentity.get("id") != null) {
                cccdOwnerId = String.valueOf(cccdIdentity.get("id"));
            }
        }

        // Lọc sơ bộ theo status & số dư trước khi gọi identity-service (tránh N+1 HTTP calls)
        List<Wallet> preFiltered = new ArrayList<>();
        for (Wallet w : allWallets) {
            String currentStatus = w.getStatus() != null ? w.getStatus().name() : "ACTIVE";
            if (filterStatus != null && !currentStatus.equalsIgnoreCase(filterStatus)) {
                continue;
            }
            double bal = w.getBalance().getAmount().doubleValue();
            if (minBalance != null && bal < minBalance) {
                continue;
            }
            if (maxBalance != null && bal > maxBalance) {
                continue;
            }
            preFiltered.add(w);
        }

        // Batch fetch toàn bộ thông tin user trong 1 HTTP round-trip thay vì O(N) calls
        Map<String, Map<String, Object>> batchIdentities = lookupIdentitiesBatch(
                preFiltered.stream().map(Wallet::getOwnerId).distinct().toList());

        for (Wallet w : preFiltered) {
            String currentStatus = w.getStatus() != null ? w.getStatus().name() : "ACTIVE";
            Map<String, Object> identity = batchIdentities.get(w.getOwnerId());
            if (identity == null) {
                identity = lookupIdentity("id", w.getOwnerId());
            }
            String phone = identity != null && identity.get("phoneNumber") != null ? String.valueOf(identity.get("phoneNumber")) : "";
            String name = identity != null && identity.get("fullName") != null ? String.valueOf(identity.get("fullName")) : "Khách hàng " + w.getOwnerId().substring(0, Math.min(8, w.getOwnerId().length()));
            String kycTier = identity != null && identity.get("kycTier") != null ? String.valueOf(identity.get("kycTier")) : "VERIFIED";
            String citizenId = identity != null && identity.get("citizenId") != null ? String.valueOf(identity.get("citizenId")) : "";

            if (kw != null && !kw.isBlank()) {
                boolean matchId = w.getId().toLowerCase().contains(kw);
                boolean matchPhone = phone.toLowerCase().contains(kw);
                boolean matchName = name.toLowerCase().contains(kw);
                boolean matchOwner = w.getOwnerId().toLowerCase().contains(kw);
                boolean matchCitizenId = !citizenId.isEmpty() && citizenId.toLowerCase().contains(kw);
                boolean matchCccdLookup = cccdOwnerId != null && w.getOwnerId().equals(cccdOwnerId);
                if (!matchId && !matchPhone && !matchName && !matchOwner && !matchCitizenId && !matchCccdLookup) {
                    continue;
                }
            }

            Map<String, Object> item = new LinkedHashMap<>();
            item.put("walletId", w.getId());
            item.put("accountNumber", w.getId());
            item.put("ownerId", w.getOwnerId());
            item.put("userId", w.getOwnerId());
            item.put("customerName", name);
            item.put("phoneNumber", phone);
            item.put("citizenId", citizenId);
            item.put("balance", w.getBalance().getAmount());
            item.put("currency", w.getBalance().getCurrency());
            item.put("status", currentStatus);
            item.put("kycTier", kycTier);
            item.put("dailyLimit", w.getDailyLimit());
            item.put("overdraftLimit", w.getOverdraftLimit());
            item.put("createdAt", w.getCreatedAt().toString());
            result.add(item);
        }

        return ResponseEntity.ok(ok("Danh sách tài khoản khách hàng (" + result.size() + " tài khoản)", result));
    }

    /**
     * Khóa hoặc Mở khóa tài khoản ví bởi Giám đốc / Admin.
     */
    @PostMapping("/admin/accounts/{walletId}/status")
    public ResponseEntity<Map<String, Object>> updateWalletStatus(
            @PathVariable String walletId,
            @RequestParam String status) {

        Optional<Wallet> walletOpt = walletPersistencePort.findWalletById(walletId);
        if (walletOpt.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(error("Không tìm thấy ví: " + walletId));
        }

        Wallet wallet = walletOpt.get();
        try {
            WalletStatus newStatus = WalletStatus.valueOf(status.trim().toUpperCase());
            wallet.setStatus(newStatus);
            walletPersistencePort.saveWallet(wallet);

            Map<String, Object> data = new LinkedHashMap<>();
            data.put("walletId", wallet.getId());
            data.put("status", newStatus.name());
            data.put("updatedAt", wallet.getUpdatedAt().toString());

            log.info("Admin updated wallet {} status to {}", walletId, newStatus);
            return ResponseEntity.ok(ok("Cập nhật trạng thái ví thành công: " + newStatus, data));
        } catch (IllegalArgumentException e) {
            return ResponseEntity.badRequest().body(error("Trạng thái không hợp lệ: " + status));
        }
    }

    /**
     * Batch tính và trả lãi tiền gửi không kỳ hạn CASA hàng tháng theo thông lệ Ngân hàng Việt Nam.
     * Áp dụng mức lãi suất 0.2%/năm tính theo số dư bình quân ngày (30 ngày/kỳ).
     */
    @PostMapping("/admin/casa-interest/accrue")
    public ResponseEntity<Map<String, Object>> accrueCasaInterest(
            @RequestParam(defaultValue = "0.2") double annualRate,
            @RequestParam(defaultValue = "30") int daysInPeriod) {

        List<Wallet> allWallets = walletPersistencePort.findAllWallets();
        int walletsAccrued = 0;
        long totalInterestPaid = 0;

        for (Wallet wallet : allWallets) {
            if (wallet.getStatus() != WalletStatus.ACTIVE) continue;
            long currentBal = wallet.getBalance().getAmount() != null ? wallet.getBalance().getAmount().longValue() : 0L;
            if (currentBal < 10000L) continue;

            long interest = (long) Math.round(currentBal * (annualRate / 100.0) * daysInPeriod / 365.0);
            if (interest >= 1L) {
                wallet.deposit(Money.of(interest, wallet.getBalance().getCurrency()));
                walletPersistencePort.saveWallet(wallet);
                totalInterestPaid += interest;
                walletsAccrued++;
            }
        }

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("walletsAccrued", walletsAccrued);
        summary.put("totalInterestPaid", totalInterestPaid);
        summary.put("annualRatePercent", annualRate);
        summary.put("daysInPeriod", daysInPeriod);
        summary.put("currency", "VND");
        summary.put("standard", "Quy chế tính lãi tiền gửi không kỳ hạn theo ngày thực tế (365 ngày)");

        log.info("CASA interest batch completed: {} wallets accrued, total payout {} VND", walletsAccrued, totalInterestPaid);
        return ResponseEntity.ok(ok("Đã tính và trả lãi tiền gửi không kỳ hạn CASA thành công", summary));
    }

    /**
     * Tính năng 4.1 — Cấp hoặc thu hồi Hạn Mức Thấu Chi cho ví của khách hàng (Overdraft Limit).
     * Số dư khả dụng = balance + overdraftLimit; lãi vay thấu chi tính theo ngày trên phần dư nợ âm.
     */
    @PostMapping("/admin/accounts/{walletId}/overdraft-limit")
    public ResponseEntity<Map<String, Object>> setOverdraftLimit(
            @PathVariable String walletId,
            @RequestParam(defaultValue = "20000000") long limit) {

        // Hạn mức thấu chi cấp trên sổ người dùng: tối thiểu 0, tối đa 200 triệu VND
        final long OVERDRAFT_CAP = 200_000_000L;
        if (limit < 0 || limit > OVERDRAFT_CAP) {
            return ResponseEntity.badRequest().body(error(
                    "Hạn mức thấu chi phải nằm trong khoảng [0 - " + OVERDRAFT_CAP + "] VND, nhận được: " + limit));
        }

        Optional<Wallet> walletOpt = walletPersistencePort.findWalletById(walletId);
        if (walletOpt.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND).body(error("Không tìm thấy ví: " + walletId));
        }

        Wallet wallet = walletOpt.get();
        wallet.setOverdraftLimit(limit);
        walletPersistencePort.saveWallet(wallet);

        java.math.BigDecimal newAvailable = wallet.getBalance().getAmount().add(java.math.BigDecimal.valueOf(limit));
        if (walletKafkaProducer != null) {
            try {
                String txId = "ODL-" + System.currentTimeMillis();
                WalletBalanceChangedPayload payload = new WalletBalanceChangedPayload(
                        wallet.getId(),
                        wallet.getBalance().getAmount(),
                        java.math.BigDecimal.valueOf(limit),
                        newAvailable,
                        wallet.getBalance().getCurrency(),
                        txId,
                        "OVERDRAFT_LIMIT"
                );
                walletKafkaProducer.publishBalanceChanged(payload);
                log.info("Published OVERDRAFT_LIMIT event to Kafka for walletId={}, limit={}, available={}",
                        walletId, limit, newAvailable);
            } catch (Exception e) {
                log.error("Failed to publish OVERDRAFT_LIMIT event to Kafka for walletId={}", walletId, e);
            }
        }

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("walletId", wallet.getId());
        data.put("ownerId", wallet.getOwnerId());
        data.put("overdraftLimit", limit);
        data.put("availableBalance", newAvailable);
        data.put("updatedAt", wallet.getUpdatedAt().toString());

        log.info("Admin set overdraft limit {} VND for wallet {}", limit, walletId);
        return ResponseEntity.ok(ok("Hạn mức thấu chi đã cập nhật thành công: " + limit + " VND", data));
    }

    /**
     * Tính năng 4.1 — Batch tính lãi vay thấu chi hàng ngày trên phần dư nợ âm.
     * Lãi trừ trực tiếp làm tăng dư nợ (balance giảm sâu hơn), không bị giới hạn bởi overdraftLimit.
     * Mặc định 16%/năm (≈ 0.0438%/ngày) — mức phổ biến của hạn mức thấu chi không bảo đảm tại Việt Nam.
     */
    @PostMapping("/admin/overdraft-interest/accrue")
    public ResponseEntity<Map<String, Object>> accrueOverdraftInterest(
            @RequestParam(defaultValue = "16.0") double annualRate,
            @RequestParam(defaultValue = "1") int daysInPeriod) {

        List<Wallet> allWallets = walletPersistencePort.findAllWallets();
        int walletsCharged = 0;
        long totalInterestCharged = 0;

        for (Wallet wallet : allWallets) {
            if (wallet.getStatus() != WalletStatus.ACTIVE) continue;
            long currentBal = wallet.getBalance().getAmount() != null ? wallet.getBalance().getAmount().longValue() : 0L;
            if (currentBal >= 0) continue; // chỉ tính lãi trên phần dư nợ âm

            long overdrawnDebt = -currentBal; // dư nợ thấu chi (số dương)
            long interest = (long) Math.round(overdrawnDebt * (annualRate / 100.0) * daysInPeriod / 365.0);
            if (interest >= 1L) {
                wallet.chargeOverdraftInterest(Money.of(interest, wallet.getBalance().getCurrency()));
                walletPersistencePort.saveWallet(wallet);
                totalInterestCharged += interest;
                walletsCharged++;
            }
        }

        Map<String, Object> summary = new LinkedHashMap<>();
        summary.put("walletsCharged", walletsCharged);
        summary.put("totalInterestCharged", totalInterestCharged);
        summary.put("annualRatePercent", annualRate);
        summary.put("daysInPeriod", daysInPeriod);
        summary.put("currency", "VND");
        summary.put("standard", "Lãi vay thấu chi tính trên phần dư nợ âm theo ngày thực tế (365 ngày)");

        log.info("Overdraft interest batch completed: {} wallets charged, total interest {} VND", walletsCharged, totalInterestCharged);
        return ResponseEntity.ok(ok("Đã tính và ghi nhận lãi vay thấu chi thành công", summary));
    }

    /**
     * XÓA TÀI KHOẢN KHÁCH HÀNG — Xoá toàn bộ thông tin: ví (wallet-service) + hồ sơ người dùng (identity-service).
     * Số dư dương được chuyển vào tài khoản treo chờ bằng outbox + bút toán kép.
     * Điều kiện: ví không bị khóa AML, không có khoản giữ chỗ và không âm.
     * Chỉ MANAGER / ADMIN mới được thực hiện thao tác này.
     */
    @DeleteMapping("/admin/accounts/{walletId}")
    public ResponseEntity<Map<String, Object>> deleteCustomerAccount(
            @PathVariable String walletId,
            @RequestHeader(value = "Authorization", required = false) String authorization,
            @RequestHeader(value = "X-User-Id", required = false) String actorId) {

        // Verify JWT at this service too; direct access to port 8082 must not trust spoofable gateway headers.
        Claims actorClaims = verifyAdminToken(authorization, actorId);
        if (actorClaims == null) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).body(error("JWT không hợp lệ hoặc đã bị thu hồi"));
        }
        if (!hasAdministrativeRole(actorClaims)) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN)
                    .body(error("Chỉ Giám đốc / Quản trị viên mới được phép xoá tài khoản khách hàng"));
        }
        if (internalApiKey == null || internalApiKey.length() < 32) {
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                    .body(error("Cấu hình xác thực nội bộ chưa sẵn sàng; chưa xóa dữ liệu nào"));
        }

        // Khóa dòng ví, ghi outbox cùng transaction rồi mới xóa ví.
        WalletAccountClosureService.ClosureResult closure = walletAccountClosureService.close(walletId);
        String ownerId = closure.ownerId();
        log.info("Admin {} closed wallet {} (ownerId={}, suspenseAmount={} {})",
                actorClaims.getSubject(), walletId, ownerId,
                closure.sweptToSuspenseAmount(), closure.currency());

        // 6. Gọi identity-service để xoá thông tin người dùng (soft delete → status = CLOSED)
        try {
            identityClient.delete()
                    .uri("/api/v1/internal/users/{id}", ownerId)
                    .header("X-Internal-Key", internalApiKey)
                    .retrieve()
                    .toBodilessEntity();
            log.info("Deleted identity profile for ownerId={}", ownerId);
        } catch (Exception e) {
            log.error("Wallet {} was deleted but identity deletion failed for ownerId={}: {}",
                    walletId, ownerId, e.getMessage());
            return ResponseEntity.status(HttpStatus.BAD_GATEWAY).body(error(
                    "Ví đã bị xoá nhưng hồ sơ identity chưa xoá được. Cần xử lý đối soát trước khi thử lại."));
        }

        // 7. Gọi ekyc-service dọn hồ sơ eKYC / sinh trắc học để tránh kẹt trùng CCCD khi đăng ký lại
        try {
            ekycClient.delete()
                    .uri("/api/v1/internal/ekyc/users/{userId}", ownerId)
                    .header("X-Internal-Key", internalApiKey)
                    .retrieve()
                    .toBodilessEntity();
            log.info("Deleted eKYC records for ownerId={}", ownerId);
        } catch (Exception e) {
            log.warn("Wallet & identity deleted for ownerId={}, but eKYC cleanup failed: {}",
                    ownerId, e.getMessage());
        }

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("walletId", walletId);
        data.put("ownerId", ownerId);
        data.put("deletedBy", actorClaims.getSubject());
        data.put("deletedAt", java.time.Instant.now().toString());
        data.put("sweptToSuspenseAmount", closure.sweptToSuspenseAmount());
        data.put("currency", closure.currency());
        data.put("suspenseAccount", WalletAccountClosureService.SUSPENSE_ACCOUNT);
        data.put("ledgerTransactionId", closure.ledgerTransactionId());

        String message = "Xoá tài khoản khách hàng thành công. Số dư "
                + closure.sweptToSuspenseAmount().toPlainString() + " " + closure.currency()
                + " đã được chuyển vào tài khoản treo chờ và chờ hạch toán sổ cái kép.";
        return ResponseEntity.ok(ok(message, data));
    }

    private Claims verifyAdminToken(String authorization, String expectedUserId) {
        if (authorization == null || !authorization.startsWith("Bearer ")) return null;
        try {
            Claims claims = Jwts.parser().verifyWith(jwtSecretKey).build()
                    .parseSignedClaims(authorization.substring(7)).getPayload();
            String userId = claims.getSubject();
            String tokenType = claims.get("type", String.class);
            if (userId == null || userId.isBlank() || !userId.equals(expectedUserId)
                    || !"ACCESS".equals(tokenType)) return null;
            String jti = claims.getId();
            if (jti != null && Boolean.TRUE.equals(redisTemplate.hasKey("identity:blacklist:" + jti))) return null;
            return claims;
        } catch (Exception e) {
            log.debug("Rejecting invalid admin JWT: {}", e.getMessage());
            return null;
        }
    }

    private boolean hasAdministrativeRole(Claims claims) {
        java.util.Set<String> roles = new java.util.HashSet<>();
        Object role = claims.get("role");
        if (role != null) roles.add(role.toString().toUpperCase(java.util.Locale.ROOT));
        Object rolesClaim = claims.get("roles");
        if (rolesClaim instanceof Iterable<?> values) {
            for (Object value : values) if (value != null) roles.add(value.toString().toUpperCase(java.util.Locale.ROOT));
        } else if (rolesClaim instanceof String value) {
            for (String part : value.split(",")) roles.add(part.trim().toUpperCase(java.util.Locale.ROOT));
        }
        return roles.contains("ADMIN") || roles.contains("ROLE_ADMIN")
                || roles.contains("MANAGER") || roles.contains("ROLE_MANAGER");
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> lookupIdentity(String field, String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        String cacheKey = field + ":" + value;
        long now = System.currentTimeMillis();
        CachedIdentity cached = identityCache.get(cacheKey);
        if (cached != null && cached.expiresAtMs() > now) {
            return cached.data();
        }
        try {
            String uri = "phone".equals(field)
                    ? "/api/v1/internal/users/by-phone?phoneNumber={value}"
                    : "/api/v1/internal/users/{value}";
            Map<String, Object> body = identityClient.get().uri(uri, value).retrieve().body(Map.class);
            if (body != null) {
                if (identityCache.size() >= 5_000) {
                    identityCache.clear();
                }
                identityCache.put(cacheKey, new CachedIdentity(body, now + 30_000L));
            }
            return body;
        } catch (org.springframework.web.client.HttpClientErrorException.NotFound e) {
            log.debug("Identity not found ({}={})", field, value);
            return null;
        } catch (Exception e) {
            log.warn("Identity lookup failed ({}={}): {}", field, value, e.getMessage());
            return null;
        }
    }

    @SuppressWarnings("unchecked")
    private Map<String, Map<String, Object>> lookupIdentitiesBatch(List<String> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return Map.of();
        }
        try {
            Map<String, Map<String, Object>> resp = identityClient.post()
                    .uri("/api/v1/internal/users/batch")
                    .body(userIds)
                    .retrieve()
                    .body(Map.class);
            return resp != null ? resp : Map.of();
        } catch (Exception e) {
            log.debug("Batch identity lookup fallback to single calls: {}", e.getMessage());
            return Map.of();
        }
    }

    /**
     * Tra cứu người dùng theo số CCCD/CMND qua identity-service nội bộ.
     */
    @SuppressWarnings("unchecked")
    private Map<String, Object> lookupIdentityByCitizenId(String citizenId) {
        try {
            return identityClient.get()
                    .uri("/api/v1/internal/users/by-citizen-id?citizenId={citizenId}", citizenId)
                    .retrieve()
                    .body(Map.class);
        } catch (org.springframework.web.client.HttpClientErrorException.NotFound e) {
            log.debug("Identity not found by citizenId ({})", citizenId);
            return null;
        } catch (Exception e) {
            log.warn("Identity lookup by citizenId failed ({}): {}", citizenId, e.getMessage());
            return null;
        }
    }

    private Map<String, Object> walletData(Wallet wallet) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", wallet.getId());
        data.put("walletId", wallet.getId());
        data.put("ownerId", wallet.getOwnerId());
        data.put("userId", wallet.getOwnerId());
        data.put("balance", wallet.getBalance().getAmount());
        data.put("currency", wallet.getBalance().getCurrency());
        data.put("status", wallet.getStatus() != null ? wallet.getStatus().name() : "ACTIVE");
        data.put("reservedBalance", wallet.getReservedBalance());
        long dailyLimit = wallet.getDailyLimit() != null ? wallet.getDailyLimit() : 50_000_000L;
        long dailySpent = wallet.getEffectiveDailySpent();
        data.put("dailyLimit", dailyLimit);
        data.put("dailySpent", dailySpent);
        data.put("dailyRemaining", Math.max(0L, dailyLimit - dailySpent));
        data.put("maxPerTransaction", wallet.getMaxPerTransaction() != null ? wallet.getMaxPerTransaction() : 100_000_000L);
        data.put("ecomDailyLimit", wallet.getEcomDailyLimit() != null ? wallet.getEcomDailyLimit() : 50_000_000L);
        data.put("atmDailyLimit", wallet.getAtmDailyLimit() != null ? wallet.getAtmDailyLimit() : 50_000_000L);
        data.put("overdraftLimit", wallet.getOverdraftLimit());
        // Số dư khả dụng = balance + overdraftLimit (tính năng 4.1 — thấu chi)
        java.math.BigDecimal overdraftDaily = wallet.getOverdraftLimit() != null
                ? java.math.BigDecimal.valueOf(wallet.getOverdraftLimit()) : java.math.BigDecimal.ZERO;
        data.put("availableBalance", wallet.getBalance().getAmount().add(overdraftDaily));
        return data;
    }

    private Map<String, Object> ok(String message, Object data) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("success", true);
        body.put("message", message);
        body.put("data", data);
        body.put("errorCode", null);
        return body;
    }

    private Map<String, Object> error(String message) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("success", false);
        body.put("message", message);
        body.put("data", null);
        body.put("errorCode", "WALLET_ERROR");
        return body;
    }

    private String asString(Object value) {
        return value != null ? String.valueOf(value) : null;
    }

    private String normalizePhone(String raw) {
        if (raw == null) return null;
        String digits = raw.replaceAll("[^0-9]", "");
        if (digits.startsWith("84") && digits.length() == 11) {
            return "0" + digits.substring(2);
        }
        if (digits.length() == 9 && !digits.startsWith("0")) {
            return "0" + digits;
        }
        return digits.isEmpty() ? raw.trim() : digits;
    }
}
