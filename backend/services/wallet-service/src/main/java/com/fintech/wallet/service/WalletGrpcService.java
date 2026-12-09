package com.fintech.wallet.service;

import com.fintech.wallet.domain.entity.Wallet;
import com.fintech.wallet.infrastructure.kafka.WalletBalanceChangedKafkaProducer;
import com.fintech.wallet.infrastructure.persistence.entity.WalletInternalOperationEntity;
import com.fintech.wallet.repository.WalletInternalOperationRepository;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import com.fintech.wallet.repository.WalletRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Duration;
import java.util.Objects;
import java.util.UUID;

/**
 * Business logic gRPC Wallet Service: Debit/Credit/Reserve/Release/CheckLimit/GetWalletByUserId.
 * Sử dụng pessimistic lock (SELECT FOR UPDATE) và Redis idempotency để đảm bảo không trùng xử lý.
 */
@Service
@Slf4j
public class WalletGrpcService {

    private static final String IDEMPOTENCY_PREFIX = "wallet:tx:processed:";
    private static final long IDEMPOTENCY_TTL_SECONDS = 86400;

    private final WalletRepository walletRepository;
    private final WalletInternalOperationRepository operationRepository;
    private final StringRedisTemplate redisTemplate;
    private final WalletBalanceChangedKafkaProducer kafkaProducer;

    public WalletGrpcService(WalletRepository walletRepository, StringRedisTemplate redisTemplate) {
        this(walletRepository, null, redisTemplate, null);
    }

    @Autowired
    public WalletGrpcService(WalletRepository walletRepository,
                             WalletInternalOperationRepository operationRepository,
                             StringRedisTemplate redisTemplate,
                             @Autowired(required = false) WalletBalanceChangedKafkaProducer kafkaProducer) {
        this.walletRepository = walletRepository;
        this.operationRepository = operationRepository;
        this.redisTemplate = redisTemplate;
        this.kafkaProducer = kafkaProducer;
    }

    /* ======================== DEBIT ======================== */

    @Transactional
    public DebitResult debitWallet(String walletId, Long amount, String transactionId, String idempotencyKey) {
        String opKey = (idempotencyKey != null && !idempotencyKey.isBlank()) ? idempotencyKey : ("debit:" + transactionId);
        Wallet wallet = walletRepository.findByIdForUpdate(walletId)
                .orElseThrow(() -> {
                    redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
                    return new IllegalArgumentException("Wallet not found: " + walletId);
                });

        WalletInternalOperationEntity previousOperation = findReplay(opKey);
        if (previousOperation != null) {
            if (isReplayMismatch(previousOperation, "DEBIT", walletId, amount, transactionId)) {
                return DebitResult.failure("DEBIT_IDEMPOTENCY_KEY_REUSED",
                        "Idempotency key đã được sử dụng cho một giao dịch khác");
            }
            if ("UNKNOWN".equals(previousOperation.getOperationStatus())) {
                return DebitResult.failure("WALLET_OPERATION_OUTCOME_UNKNOWN",
                        "Wallet chưa thể xác định kết quả của lần xử lý trước");
            }
            return DebitResult.success(previousOperation.getBalanceAfter());
        }
        if (operationRepository == null) {
            if (!isIdempotent(opKey)) {
                return DebitResult.failure("DEBIT_IDEMPOTENT", "Giao dịch đã được xử lý: " + transactionId);
            }
        } else if (!acquireOperationKey(opKey)) {
            saveUnknownOperation(opKey, walletId, "DEBIT", transactionId, amount);
            return DebitResult.failure("WALLET_OPERATION_OUTCOME_UNKNOWN",
                    "Wallet đang đối chiếu kết quả của lần xử lý trước");
        }

        if (!wallet.isActive()) {
            redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
            return DebitResult.failure("DEBIT_WALLET_FROZEN", "Ví không hoạt động: " + walletId);
        }

        wallet.resetDailySpentIfNewDay();
        long dailySpent = wallet.getDailySpent() != null ? wallet.getDailySpent() : 0L;
        long dailyLimit = wallet.getDailyLimit() != null ? wallet.getDailyLimit() : 50_000_000L;
        long maxPerTx = wallet.getMaxPerTransaction() != null ? wallet.getMaxPerTransaction() : 100_000_000L;

        if (maxPerTx > 0 && amount > maxPerTx) {
            redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
            return DebitResult.failure("DEBIT_TX_LIMIT_EXCEEDED",
                    "Số tiền vượt hạn mức tối đa mỗi giao dịch (" + maxPerTx + " VND)");
        }
        if (dailyLimit > 0 && (dailySpent + amount) > dailyLimit) {
            redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
            return DebitResult.failure("DEBIT_DAILY_LIMIT_EXCEEDED",
                    "Giao dịch vượt hạn mức ngày (" + dailySpent + " + " + amount + " > " + dailyLimit + " VND)");
        }

        if (wallet.getBalance() == null || wallet.getBalance() < amount) {
            // Tính năng 4.1: Hạn mức thấu chi — cho phép số dư âm tới -overdraft_limit
            long overdraft = wallet.getOverdraftLimit() != null ? wallet.getOverdraftLimit() : 0L;
            long available = (wallet.getBalance() != null ? wallet.getBalance() : 0L) + overdraft;
            if (available < amount) {
                redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
                return DebitResult.failure("DEBIT_INSUFFICIENT_BALANCE",
                        "Không đủ số dư khả dụng (kể cả hạn mức thấu chi " + overdraft + ")");
            }
        }

        long previousBalance = wallet.getBalance() != null ? wallet.getBalance() : 0L;
        wallet.setBalance(previousBalance - amount);
        wallet.setDailySpent(dailySpent + amount);
        walletRepository.save(wallet);
        saveOperation(opKey, walletId, "DEBIT", transactionId, amount, wallet.getBalance());

        if (kafkaProducer != null) {
            try {
                kafkaProducer.publishBalanceChanged(WalletBalanceChangedPayload.debit(
                        wallet.getId(),
                        BigDecimal.valueOf(previousBalance),
                        BigDecimal.valueOf(amount),
                        wallet.getCurrency() != null ? wallet.getCurrency() : "VND",
                        transactionId
                ));
            } catch (Exception e) {
                log.warn("Không thể publish sự kiện biến động số dư debit cho ví {}: {}", walletId, e.getMessage());
            }
        }

        return DebitResult.success(wallet.getBalance());
    }

    /* ======================== CREDIT ======================== */

    @Transactional
    public CreditResult creditWallet(String walletId, Long amount, String transactionId, String idempotencyKey) {
        String opKey = (idempotencyKey != null && !idempotencyKey.isBlank()) ? idempotencyKey : ("credit:" + transactionId);
        Wallet wallet = walletRepository.findByIdForUpdate(walletId)
                .orElseThrow(() -> {
                    redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
                    return new IllegalArgumentException("Wallet not found: " + walletId);
                });

        WalletInternalOperationEntity previousOperation = findReplay(opKey);
        if (previousOperation != null) {
            if (isReplayMismatch(previousOperation, "CREDIT", walletId, amount, transactionId)) {
                return CreditResult.failure("CREDIT_IDEMPOTENCY_KEY_REUSED",
                        "Idempotency key đã được sử dụng cho một giao dịch khác");
            }
            if ("UNKNOWN".equals(previousOperation.getOperationStatus())) {
                return CreditResult.failure("WALLET_OPERATION_OUTCOME_UNKNOWN",
                        "Wallet chưa thể xác định kết quả của lần xử lý trước");
            }
            return CreditResult.success(previousOperation.getBalanceAfter());
        }
        if (operationRepository == null) {
            if (!isIdempotent(opKey)) {
                return CreditResult.failure("CREDIT_IDEMPOTENT", "Giao dịch đã được xử lý: " + transactionId);
            }
        } else if (!acquireOperationKey(opKey)) {
            saveUnknownOperation(opKey, walletId, "CREDIT", transactionId, amount);
            return CreditResult.failure("WALLET_OPERATION_OUTCOME_UNKNOWN",
                    "Wallet đang đối chiếu kết quả của lần xử lý trước");
        }

        if (!wallet.isActive()) {
            redisTemplate.delete(IDEMPOTENCY_PREFIX + opKey);
            return CreditResult.failure("CREDIT_WALLET_FROZEN", "Ví không hoạt động: " + walletId);
        }

        long previousBalance = wallet.getBalance() != null ? wallet.getBalance() : 0L;
        wallet.setBalance(previousBalance + amount);
        walletRepository.save(wallet);
        saveOperation(opKey, walletId, "CREDIT", transactionId, amount, wallet.getBalance());

        if (kafkaProducer != null) {
            try {
                kafkaProducer.publishBalanceChanged(WalletBalanceChangedPayload.credit(
                        wallet.getId(),
                        BigDecimal.valueOf(previousBalance),
                        BigDecimal.valueOf(amount),
                        wallet.getCurrency() != null ? wallet.getCurrency() : "VND",
                        transactionId
                ));
            } catch (Exception e) {
                log.warn("Không thể publish sự kiện biến động số dư credit cho ví {}: {}", walletId, e.getMessage());
            }
        }

        return CreditResult.success(wallet.getBalance());
    }

    /* ======================== RESERVE ======================== */

    @Transactional
    public ReserveResult reserveBalance(String walletId, Long amount, String transactionId, int reserveDurationSeconds) {
        Wallet wallet = walletRepository.findByIdForUpdate(walletId)
                .orElseThrow(() -> new IllegalArgumentException("Wallet not found: " + walletId));

        if (!wallet.isActive()) {
            return ReserveResult.failure("RESERVE_WALLET_FROZEN", "Ví không hoạt động");
        }

        wallet.resetDailySpentIfNewDay();
        long dailySpent = wallet.getDailySpent() != null ? wallet.getDailySpent() : 0L;
        long dailyLimit = wallet.getDailyLimit() != null ? wallet.getDailyLimit() : 50_000_000L;
        long maxPerTx = wallet.getMaxPerTransaction() != null ? wallet.getMaxPerTransaction() : 100_000_000L;

        if (maxPerTx > 0 && amount > maxPerTx) {
            return ReserveResult.failure("RESERVE_TX_LIMIT_EXCEEDED",
                    "Số tiền vượt hạn mức tối đa mỗi giao dịch (" + maxPerTx + " VND)");
        }
        if (dailyLimit > 0 && (dailySpent + amount) > dailyLimit) {
            return ReserveResult.failure("RESERVE_DAILY_LIMIT_EXCEEDED",
                    "Giao dịch vượt hạn mức ngày (" + dailySpent + " + " + amount + " > " + dailyLimit + " VND)");
        }

        Long available = wallet.effectiveAvailableBalance();
        if (available == null || available < amount) {
            return ReserveResult.failure("RESERVE_INSUFFICIENT",
                    "Không đủ số dư khả dụng (kể cả hạn mức thấu chi)");
        }

        wallet.setReservedBalance(wallet.getReservedBalance() + amount);
        String reservationId = UUID.randomUUID().toString();
        walletRepository.save(wallet);

        // Lưu reservation vào Redis để release sau này
        redisTemplate.opsForValue()
                .setIfAbsent("wallet:reservation:" + reservationId, walletId + ":" + amount,
                        Duration.ofSeconds(reserveDurationSeconds > 0 ? reserveDurationSeconds : 3600));

        return ReserveResult.success(amount, reservationId);
    }

    /* ======================== RELEASE ======================== */

    @Transactional
    public ReleaseResult releaseBalance(String reservationId, String transactionId) {
        String raw = redisTemplate.opsForValue().get("wallet:reservation:" + reservationId);
        if (raw == null) {
            return ReleaseResult.failure("RELEASE_NOT_FOUND", "Không tìm thấy reservation: " + reservationId);
        }

        String[] parts = raw.split(":");
        String walletId = parts[0];
        Long amount = Long.valueOf(parts[1]);

        Wallet wallet = walletRepository.findByIdForUpdate(walletId)
                .orElseThrow(() -> new IllegalArgumentException("Wallet not found: " + walletId));

        wallet.setReservedBalance(Math.max(0L, wallet.getReservedBalance() - amount));
        walletRepository.save(wallet);

        redisTemplate.delete("wallet:reservation:" + reservationId);
        return ReleaseResult.success();
    }

    /* ======================== CHECK LIMIT ======================== */

    public LimitCheckResult checkLimit(String walletId, Long amount, String transactionType, String userId) {
        Wallet wallet = walletRepository.findById(walletId)
                .orElseThrow(() -> new IllegalArgumentException("Wallet not found: " + walletId));

        wallet.resetDailySpentIfNewDay();
        Long available = wallet.effectiveAvailableBalance();
        long dailyLimit = wallet.getDailyLimit() != null ? wallet.getDailyLimit() : 50_000_000L;
        long dailySpent = wallet.getDailySpent() != null ? wallet.getDailySpent() : 0L;
        long maxPerTx = wallet.getMaxPerTransaction() != null ? wallet.getMaxPerTransaction() : 100_000_000L;
        long dailyRemaining = Math.max(0L, dailyLimit - dailySpent);

        boolean allowed = wallet.isActive() && available != null && available >= amount;

        return LimitCheckResult.builder()
                .allowed(allowed)
                .availableBalance(available)
                .dailyLimitRemaining(dailyRemaining)
                .transactionLimitRemaining(maxPerTx > 0 ? Math.min(available != null ? available : 0L, maxPerTx) : available)
                .errorCode(allowed ? null : "LIMIT_EXCEEDED")
                .errorMessage(allowed ? null : "Vượt hạn mức hoặc không đủ số dư")
                .build();
    }

    /* ======================== GET WALLET BY USER ID ======================== */

    public GetWalletResult getWalletByUserId(String userId) {
        if (userId == null || userId.isBlank()) {
            return GetWalletResult.notFound();
        }
        String cleanId = userId.trim();
        Wallet wallet = walletRepository.findByUserId(cleanId)
                .or(() -> walletRepository.findById(cleanId))
                .orElse(null);
        if (wallet == null) {
            return GetWalletResult.notFound();
        }
        return GetWalletResult.found(wallet.getId(), wallet.getUserId(), wallet.getBalance(),
                wallet.getCurrency(), wallet.getStatus());
    }

    /* ======================== Helpers ======================== */

    private boolean isIdempotent(String transactionId) {
        if (transactionId == null) return true;
        String key = IDEMPOTENCY_PREFIX + transactionId;
        Boolean set = redisTemplate.opsForValue().setIfAbsent(key, "1", Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        return Boolean.TRUE.equals(set);
    }

    private boolean acquireOperationKey(String idempotencyKey) {
        Boolean acquired = redisTemplate.opsForValue().setIfAbsent(
                IDEMPOTENCY_PREFIX + idempotencyKey,
                "1",
                Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        return Boolean.TRUE.equals(acquired);
    }

    private WalletInternalOperationEntity findReplay(String idempotencyKey) {
        if (operationRepository == null) return null;
        return operationRepository.findById(idempotencyKey).orElse(null);
    }

    private boolean isReplayMismatch(
            WalletInternalOperationEntity previous,
            String operationType,
            String walletId,
            Long amount,
            String transactionId) {
        return !Objects.equals(previous.getOperationType(), operationType)
                || !Objects.equals(previous.getWalletId(), walletId)
                || !Objects.equals(previous.getTransactionId(), transactionId)
                || amount == null
                || previous.getAmount() != amount.longValue();
    }

    private void saveOperation(
            String idempotencyKey,
            String walletId,
            String operationType,
            String transactionId,
            long amount,
            long balanceAfter) {
        if (operationRepository == null) return;
        WalletInternalOperationEntity operation = new WalletInternalOperationEntity();
        operation.setIdempotencyKey(idempotencyKey);
        operation.setWalletId(walletId);
        operation.setOperationType(operationType);
        operation.setTransactionId(transactionId);
        operation.setAmount(amount);
        operation.setOperationStatus("COMPLETED");
        operation.setBalanceAfter(balanceAfter);
        operationRepository.save(operation);
    }

    private void saveUnknownOperation(
            String idempotencyKey,
            String walletId,
            String operationType,
            String transactionId,
            long amount) {
        WalletInternalOperationEntity operation = new WalletInternalOperationEntity();
        operation.setIdempotencyKey(idempotencyKey);
        operation.setWalletId(walletId);
        operation.setOperationType(operationType);
        operation.setTransactionId(transactionId);
        operation.setAmount(amount);
        operation.setOperationStatus("UNKNOWN");
        operationRepository.save(operation);
    }

    /* ======================== Result types ======================== */

    public static class DebitResult {
        public final boolean success;
        public final Long balanceAfter;
        public final String errorCode;
        public final String errorMessage;

        private DebitResult(boolean success, Long balanceAfter, String errorCode, String errorMessage) {
            this.success = success; this.balanceAfter = balanceAfter;
            this.errorCode = errorCode; this.errorMessage = errorMessage;
        }

        public static DebitResult success(Long balanceAfter) {
            return new DebitResult(true, balanceAfter, null, null);
        }

        public static DebitResult failure(String errorCode, String errorMessage) {
            return new DebitResult(false, null, errorCode, errorMessage);
        }
    }

    public static class CreditResult {
        public final boolean success;
        public final Long balanceAfter;
        public final String errorCode;
        public final String errorMessage;

        private CreditResult(boolean success, Long balanceAfter, String errorCode, String errorMessage) {
            this.success = success; this.balanceAfter = balanceAfter;
            this.errorCode = errorCode; this.errorMessage = errorMessage;
        }

        public static CreditResult success(Long balanceAfter) {
            return new CreditResult(true, balanceAfter, null, null);
        }

        public static CreditResult failure(String errorCode, String errorMessage) {
            return new CreditResult(false, null, errorCode, errorMessage);
        }
    }

    public static class ReserveResult {
        public final boolean success;
        public final Long reservedAmount;
        public final String reservationId;
        public final String errorCode;
        public final String errorMessage;

        private ReserveResult(boolean success, Long reservedAmount, String reservationId, String errorCode, String errorMessage) {
            this.success = success; this.reservedAmount = reservedAmount;
            this.reservationId = reservationId; this.errorCode = errorCode; this.errorMessage = errorMessage;
        }

        public static ReserveResult success(Long reservedAmount, String reservationId) {
            return new ReserveResult(true, reservedAmount, reservationId, null, null);
        }

        public static ReserveResult failure(String errorCode, String errorMessage) {
            return new ReserveResult(false, null, null, errorCode, errorMessage);
        }
    }

    public static class ReleaseResult {
        public final boolean success;
        public final String errorCode;
        public final String errorMessage;

        private ReleaseResult(boolean success, String errorCode, String errorMessage) {
            this.success = success; this.errorCode = errorCode; this.errorMessage = errorMessage;
        }

        public static ReleaseResult success() {
            return new ReleaseResult(true, null, null);
        }

        public static ReleaseResult failure(String errorCode, String errorMessage) {
            return new ReleaseResult(false, errorCode, errorMessage);
        }
    }

    public static class LimitCheckResult {
        public final boolean allowed;
        public final Long availableBalance;
        public final Long dailyLimitRemaining;
        public final Long transactionLimitRemaining;
        public final String errorCode;
        public final String errorMessage;

        private LimitCheckResult(boolean allowed, Long availableBalance, Long dailyLimitRemaining,
                                 Long transactionLimitRemaining, String errorCode, String errorMessage) {
            this.allowed = allowed;
            this.availableBalance = availableBalance;
            this.dailyLimitRemaining = dailyLimitRemaining;
            this.transactionLimitRemaining = transactionLimitRemaining;
            this.errorCode = errorCode;
            this.errorMessage = errorMessage;
        }

        public static Builder builder() {
            return new Builder();
        }

        public static class Builder {
            private boolean allowed;
            private Long availableBalance;
            private Long dailyLimitRemaining;
            private Long transactionLimitRemaining;
            private String errorCode;
            private String errorMessage;

            public Builder allowed(boolean allowed) { this.allowed = allowed; return this; }
            public Builder availableBalance(Long availableBalance) { this.availableBalance = availableBalance; return this; }
            public Builder dailyLimitRemaining(Long dailyLimitRemaining) { this.dailyLimitRemaining = dailyLimitRemaining; return this; }
            public Builder transactionLimitRemaining(Long transactionLimitRemaining) { this.transactionLimitRemaining = transactionLimitRemaining; return this; }
            public Builder errorCode(String errorCode) { this.errorCode = errorCode; return this; }
            public Builder errorMessage(String errorMessage) { this.errorMessage = errorMessage; return this; }
            public LimitCheckResult build() {
                return new LimitCheckResult(allowed, availableBalance, dailyLimitRemaining, transactionLimitRemaining, errorCode, errorMessage);
            }
        }
    }

    public static class GetWalletResult {
        public final boolean found;
        public final String walletId;
        public final String userId;
        public final Long balance;
        public final String currency;
        public final String status;
        public final String errorCode;
        public final String errorMessage;

        private GetWalletResult(boolean found, String walletId, String userId, Long balance, String currency, String status,
                                String errorCode, String errorMessage) {
            this.found = found; this.walletId = walletId; this.userId = userId;
            this.balance = balance; this.currency = currency; this.status = status;
            this.errorCode = errorCode; this.errorMessage = errorMessage;
        }

        public static GetWalletResult found(String walletId, String userId, Long balance, String currency, String status) {
            return new GetWalletResult(true, walletId, userId, balance, currency, status, null, null);
        }

        public static GetWalletResult notFound() {
            return new GetWalletResult(false, null, null, null, null, null, "WALLET_NOT_FOUND", "Không tìm thấy ví");
        }
    }
}
