package com.fintech.payment.saga;

import com.fintech.payment.domain.entity.OutboxEvent;
import com.fintech.payment.domain.entity.Transaction;
import com.fintech.payment.grpc.RiskCheckPort;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletBalanceResult;
import com.fintech.payment.repository.OutboxEventRepository;
import com.fintech.payment.repository.TransactionRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.lang.Nullable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.scheduling.annotation.Scheduled;

import java.time.Instant;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.function.Supplier;

/**
 * Saga Orchestrator điều phối giao dịch P2P Transfer giữa Payment Service và Wallet Service.
 *
 * Luồng (theo docs/architecture/5.md Giai đoạn 4):
 *   1. Resolve ví nguồn/đích qua gRPC GetWalletByUserId
 *   2. Tạo Transaction INITIATED + Outbox PENDING (TransactionInitiatedEvent) - cùng 1 DB TX
 *   3. gRPC Debit ví người gửi -> thành công: DEBITED
 *   4. gRPC Credit ví người nhận ->
 *        - thành công: SUCCESS + Outbox TransactionCompletedEvent (publish TRANSACTION_COMPLETED)
 *        - thất bại xác định: kích hoạt Auto-Reversal -> gRPC Credit hoàn tiền ví gửi
 *        - kết quả không xác định: giữ Saga pending và retry cùng idempotency key
 *          cho đến khi Wallet xác nhận kết quả
 */
@Slf4j
@Service
public class PaymentSagaOrchestrator {

    private static final String IDEMPOTENCY_PREFIX = "saga:p2p:idempotency:";
    private static final long IDEMPOTENCY_TTL_SECONDS = 3600;
    private static final long WALLET_CACHE_TTL_MS = 300_000L;
    private static final int WALLET_CACHE_MAX_SIZE = 10_000;

    private record CachedWalletId(String walletId, long expiresAtMs) {}

    private static final ExecutorService SAGA_ASYNC_EXECUTOR = new ThreadPoolExecutor(
            2, 4, 30L, TimeUnit.SECONDS,
            new LinkedBlockingQueue<>(256),
            r -> {
                Thread t = new Thread(r, "saga-async-worker");
                t.setDaemon(true);
                return t;
            },
            new ThreadPoolExecutor.DiscardPolicy());

    private final WalletGrpcClient walletGrpcClient;
    private final TransactionRepository transactionRepository;
    private final OutboxEventRepository outboxEventRepository;
    private final ObjectMapper objectMapper;
    private final StringRedisTemplate redisTemplate;
    private final TransactionTemplate transactionTemplate;
    private final RiskCheckPort riskCheckPort;
    private final String riskMode;
    private final boolean blockOnReview;
    private final boolean shadowRiskAsync;
    private final Map<String, CachedWalletId> walletIdCache = new ConcurrentHashMap<>();
    private com.fintech.payment.outbox.OutboxRelay outboxRelay;

    public PaymentSagaOrchestrator(WalletGrpcClient walletGrpcClient,
                                   TransactionRepository transactionRepository,
                                   OutboxEventRepository outboxEventRepository,
                                   ObjectMapper objectMapper,
                                   StringRedisTemplate redisTemplate) {
        this(walletGrpcClient, transactionRepository, outboxEventRepository, objectMapper, redisTemplate,
                null, null, "off", false, false);
    }

    public PaymentSagaOrchestrator(WalletGrpcClient walletGrpcClient,
                                   TransactionRepository transactionRepository,
                                   OutboxEventRepository outboxEventRepository,
                                   ObjectMapper objectMapper,
                                   StringRedisTemplate redisTemplate,
                                   @Nullable TransactionTemplate transactionTemplate) {
        this(walletGrpcClient, transactionRepository, outboxEventRepository, objectMapper, redisTemplate,
                transactionTemplate, null, "off", false, false);
    }

    public PaymentSagaOrchestrator(WalletGrpcClient walletGrpcClient,
                                   TransactionRepository transactionRepository,
                                   OutboxEventRepository outboxEventRepository,
                                   ObjectMapper objectMapper,
                                   StringRedisTemplate redisTemplate,
                                   @Nullable TransactionTemplate transactionTemplate,
                                   @Nullable RiskCheckPort riskCheckPort,
                                   String riskMode,
                                   boolean blockOnReview) {
        this(walletGrpcClient, transactionRepository, outboxEventRepository, objectMapper, redisTemplate,
                transactionTemplate, riskCheckPort, riskMode, blockOnReview, false);
    }

    @Autowired
    public PaymentSagaOrchestrator(WalletGrpcClient walletGrpcClient,
                                   TransactionRepository transactionRepository,
                                   OutboxEventRepository outboxEventRepository,
                                   ObjectMapper objectMapper,
                                   StringRedisTemplate redisTemplate,
                                   @Nullable TransactionTemplate transactionTemplate,
                                   @Autowired(required = false) @Nullable RiskCheckPort riskCheckPort,
                                   @Value("${risk.mode:off}") String riskMode,
                                   @Value("${risk.block-on-review:false}") boolean blockOnReview,
                                   @Value("${risk.shadow-async:true}") boolean shadowRiskAsync) {
        this.walletGrpcClient = walletGrpcClient;
        this.transactionRepository = transactionRepository;
        this.outboxEventRepository = outboxEventRepository;
        this.objectMapper = objectMapper;
        this.redisTemplate = redisTemplate;
        this.transactionTemplate = transactionTemplate;
        this.riskCheckPort = riskCheckPort;
        this.riskMode = riskMode != null ? riskMode : "off";
        this.blockOnReview = blockOnReview;
        this.shadowRiskAsync = shadowRiskAsync;
    }

    @Autowired(required = false)
    public void setOutboxRelay(com.fintech.payment.outbox.OutboxRelay outboxRelay) {
        this.outboxRelay = outboxRelay;
    }

    private void wakeupOutbox() {
        if (outboxRelay != null) {
            outboxRelay.triggerAsync();
        }
    }

    private <T> T executeInTx(Supplier<T> action) {
        if (transactionTemplate != null) {
            return transactionTemplate.execute(status -> action.get());
        }
        return action.get();
    }

    private void executeInTx(Runnable action) {
        if (transactionTemplate != null) {
            transactionTemplate.executeWithoutResult(status -> action.run());
        } else {
            action.run();
        }
    }

    /**
     * Entry point chuyển tiền P2P với Saga + Auto-Reversal.
     * Tách biệt các cuộc gọi gRPC ra ngoài DB Transaction để tránh cạn kiệt pool kết nối (Connection Starvation).
     */
    public SagaContext transferP2p(String sourceUserId, String targetUserId,
                                   Long amount, String currency, String note, String idempotencyKey) {
        if (sourceUserId == null || targetUserId == null) {
            throw new IllegalArgumentException("sourceUserId và targetUserId là bắt buộc");
        }
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Số tiền phải lớn hơn 0");
        }
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            throw new IllegalArgumentException("Idempotency key là bắt buộc cho giao dịch chuyển tiền");
        }

        // Guard idempotency bằng Redis (chống xử lý trùng request)
        String lockKey = IDEMPOTENCY_PREFIX + idempotencyKey;
        Boolean acquired = redisTemplate.opsForValue()
                .setIfAbsent(lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        if (Boolean.FALSE.equals(acquired)) {
            // Saga đang xử lý; trạng thái hiện tại cho phép client poll hoặc retry cùng key.
            return transactionRepository.findByIdempotencyKey(idempotencyKey)
                    .map(transaction -> {
                        validateIdempotencyRequest(transaction, sourceUserId, targetUserId, amount, currency);
                        return toContext(transaction);
                    })
                    .orElseThrow(() -> new IllegalStateException("Yêu cầu đang được xử lý, vui lòng thử lại sau"));
        }

        SagaContext ctx;
        try {
            Optional<Transaction> existing = transactionRepository.findByIdempotencyKey(idempotencyKey);
            if (existing.isPresent()) {
                Transaction transaction = existing.get();
                validateIdempotencyRequest(transaction, sourceUserId, targetUserId, amount, currency);
                ctx = toContext(transaction);
                if (isTerminalTransferStatus(ctx.getStatus())) {
                    return ctx;
                }
            } else {
                ctx = new SagaContext();
                ctx.setIdempotencyKey(idempotencyKey);
                ctx.setSourceUserId(sourceUserId);
                ctx.setTargetUserId(targetUserId);
                ctx.setAmount(amount);
                ctx.setCurrency(currency != null ? currency : "VND");
                ctx.setNote(note);
                ctx.setStatus("INITIATED");
                ctx.setCurrentStep("RESOLVE_WALLET");

                // Bước 0: Tra cứu ví nguồn & đích từ Wallet Service (gRPC ngoài DB TX)
                resolveWallets(ctx);

                // Bước 0.5: CHECK_RISK trước khi khóa/trừ tiền (off | shadow | enforce)
                ctx.setCurrentStep("CHECK_RISK");
                enforceOrShadowRiskCheck(
                        idempotencyKey, sourceUserId, ctx.getSourceWalletId(),
                        amount, ctx.getCurrency(), "TRANSFER");

                // Bước 1: Tạo transaction + outbox Initiated (cục bộ 1 DB transaction)
                Transaction transaction = executeInTx(
                        () -> createTransactionAndOutbox(ctx, "INITIATED", "TransactionInitiatedEvent"));
                ctx.setTransactionId(transaction.getId());
                ctx.setTransactionCode(transaction.getTransactionCode());
            }
        } catch (Exception e) {
            redisTemplate.delete(lockKey);
            if (e instanceof RuntimeException re) throw re;
            throw new IllegalStateException("Saga P2P khởi tạo thất bại: " + e.getMessage(), e);
        }

        SagaContext result = continueTransfer(ctx);
        if (isPendingTransferStatus(result.getStatus())) {
            // Cho phép client retry cùng idempotency key để tiếp tục xác định kết quả gRPC.
            redisTemplate.delete(lockKey);
        }
        return result;
    }

    private SagaContext continueTransfer(SagaContext ctx) {
        try {
            if ("PENDING_REVERSAL".equals(ctx.getStatus())) {
                return autoReverse(ctx, ctx.getFailureReason() != null
                        ? ctx.getFailureReason()
                        : "Đang tiếp tục xác nhận hoàn tiền");
            }
            if ("INITIATED".equals(ctx.getStatus()) || "PENDING_DEBIT".equals(ctx.getStatus())) {
                // Lưu checkpoint trước gRPC để retry cùng key có thể tiếp tục đúng bước.
                markPending(ctx, "PENDING_DEBIT", "Đang xác nhận kết quả trừ tiền từ ví nguồn");
                WalletBalanceResult debit = walletGrpcClient.debit(
                        ctx.getSourceWalletId(), ctx.getAmount(), ctx.getTransactionId(), ctx.getIdempotencyKey());
                if (!debit.isSuccess()) {
                    if (isUnknownWalletOutcome(debit.getErrorCode())) {
                        return markPending(ctx, "PENDING_DEBIT", debit.getErrorMessage());
                    }
                    return executeInTx(() -> handleDebitFailure(ctx, debit.getErrorCode(), debit.getErrorMessage()));
                }
                ctx.sourceDebited(String.valueOf(debit.getBalanceAfter()));
                executeInTx(() -> updateTransactionStatus(ctx.getTransactionId(), "DEBITED", debit.getBalanceAfter(), null));
            }

            if ("DEBITED".equals(ctx.getStatus()) || "PENDING_CREDIT".equals(ctx.getStatus())) {
                // Bước 3: Credit ví người nhận (gRPC ngoài DB TX)
                markPending(ctx, "PENDING_CREDIT", "Đang xác nhận kết quả ghi có cho người nhận");
                WalletBalanceResult credit = walletGrpcClient.credit(
                        ctx.getTargetWalletId(), ctx.getAmount(), ctx.getTransactionId(), ctx.getIdempotencyKey() + ":credit");
                if (!credit.isSuccess()) {
                    if (isUnknownWalletOutcome(credit.getErrorCode())) {
                        return markPending(ctx, "PENDING_CREDIT", credit.getErrorMessage());
                    }
                    // Chỉ bù trừ khi Wallet Service trả kết quả thất bại xác định.
                    return autoReverse(ctx, "Credit thất bại: " + (credit.getErrorMessage() != null ? credit.getErrorMessage() : credit.getErrorCode()));
                }
                ctx.targetCredited(String.valueOf(credit.getBalanceAfter()));
            } else if (!"PENDING_COMPLETION".equals(ctx.getStatus())) {
                throw new IllegalStateException("Trạng thái Saga không hỗ trợ tiếp tục: " + ctx.getStatus());
            }

            // Bước 4: Hoàn thành giao dịch (cục bộ 1 DB transaction)
            ctx.setFailureReason(null);
            ctx.succeeded();
            executeInTx(() -> completeTransaction(ctx));
            try {
                wakeupOutbox();
            } catch (Exception e) {
                log.warn("Không thể đánh thức Outbox Relay cho giao dịch {}: {}", ctx.getTransactionId(), e.getMessage());
            }
            return ctx;

        } catch (Exception e) {
            // Credit đã được xác nhận thì không hoàn tiền chỉ vì bước ghi trạng thái DB lỗi.
            if ("CREDITED".equals(ctx.getStatus()) || "SUCCESS".equals(ctx.getStatus())) {
                return markPending(ctx, "PENDING_COMPLETION", "Tiền đã ghi có; đang hoàn tất trạng thái giao dịch");
            }
            if (!ctx.isReversed() && "DEBITED".equals(ctx.getStatus())) {
                return autoReverse(ctx, "Saga ngoại lệ: " + e.getMessage());
            }
            if ("PENDING_DEBIT".equals(ctx.getStatus())
                    || "PENDING_CREDIT".equals(ctx.getStatus())
                    || "PENDING_REVERSAL".equals(ctx.getStatus())) {
                return markPending(ctx, ctx.getStatus(), e.getMessage());
            }
            ctx.failed(e.getMessage());
            executeInTx(() -> markTransactionFailed(ctx.getTransactionId(), e.getMessage()));
            throw new IllegalStateException("Saga P2P thất bại: " + e.getMessage(), e);
        }
    }

    private SagaContext markPending(SagaContext ctx, String status, String reason) {
        ctx.setStatus(status);
        ctx.setCurrentStep(status);
        ctx.setFailureReason(reason);
        executeInTx(() -> transactionRepository.findById(ctx.getTransactionId()).ifPresent(tx -> {
            tx.setStatus(status);
            tx.setFailureReason(reason);
            if (ctx.getSourceBalanceAfter() != null) {
                tx.setSourceBalanceAfter(toLong(ctx.getSourceBalanceAfter()));
            }
            if (ctx.getTargetBalanceAfter() != null) {
                tx.setTargetBalanceAfter(toLong(ctx.getTargetBalanceAfter()));
            }
            transactionRepository.save(tx);
        }));
        return ctx;
    }

    private boolean isPendingTransferStatus(String status) {
        return "PENDING_DEBIT".equals(status)
                || "PENDING_CREDIT".equals(status)
                || "PENDING_REVERSAL".equals(status)
                || "PENDING_COMPLETION".equals(status);
    }

    private boolean isUnknownWalletOutcome(String errorCode) {
        return "GRPC_OUTCOME_UNKNOWN".equals(errorCode)
                || "WALLET_OPERATION_OUTCOME_UNKNOWN".equals(errorCode)
                || "DEBIT_IDEMPOTENT".equals(errorCode)
                || "CREDIT_IDEMPOTENT".equals(errorCode);
    }

    private boolean isTerminalTransferStatus(String status) {
        return "SUCCESS".equals(status)
                || "FAILED".equals(status)
                || "REVERSED".equals(status)
                || "REVERSAL_FAILED".equals(status);
    }

    private void validateIdempotencyRequest(
            Transaction transaction,
            String sourceUserId,
            String targetUserId,
            Long amount,
            String currency) {
        String requestedCurrency = currency != null ? currency : "VND";
        if (!sourceUserId.equals(transaction.getSenderId())
                || !targetUserId.equals(transaction.getReceiverId())
                || !amount.equals(transaction.getAmount())
                || !requestedCurrency.equalsIgnoreCase(transaction.getCurrency())) {
            throw new IllegalArgumentException("Idempotency key đã được dùng cho một yêu cầu khác");
        }
    }

    @Scheduled(fixedDelayString = "${saga.pending-retry-interval-ms:30000}")
    public void retryPendingTransfers() {
        var pendingTransactions = transactionRepository.findByStatusInAndTypeOrderByUpdatedAtAsc(
                java.util.List.of("PENDING_DEBIT", "PENDING_CREDIT", "PENDING_REVERSAL", "PENDING_COMPLETION"),
                "TRANSFER",
                PageRequest.of(0, 100));

        for (Transaction candidate : pendingTransactions) {
            String idempotencyKey = candidate.getIdempotencyKey();
            if (idempotencyKey == null || idempotencyKey.isBlank()) {
                continue;
            }

            String lockKey = IDEMPOTENCY_PREFIX + idempotencyKey;
            Boolean acquired = redisTemplate.opsForValue().setIfAbsent(
                    lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
            if (!Boolean.TRUE.equals(acquired)) {
                continue;
            }

            try {
                Transaction current = transactionRepository.findById(candidate.getId()).orElse(null);
                if (current == null || !isPendingTransferStatus(current.getStatus())) {
                    continue;
                }
                SagaContext result = continueTransfer(toContext(current));
                if (!isPendingTransferStatus(result.getStatus())) {
                    log.info("Pending transfer {} reconciled to status {}", current.getId(), result.getStatus());
                }
            } catch (Exception e) {
                log.warn("Pending transfer reconciliation failed txId={}: {}", candidate.getId(), e.getMessage());
            } finally {
                try {
                    Transaction latest = transactionRepository.findById(candidate.getId()).orElse(null);
                    if (latest == null || isPendingTransferStatus(latest.getStatus())) {
                        redisTemplate.delete(lockKey);
                    }
                } catch (Exception e) {
                    log.warn("Could not release reconciliation guard txId={}: {}", candidate.getId(), e.getMessage());
                }
            }
        }
    }

    /**
     * Nạp tiền vào ví người dùng (User Deposit).
     */
    public SagaContext deposit(String userId, String walletId, Long amount, String currency, String idempotencyKey) {
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Số tiền nạp phải lớn hơn 0");
        }

        String resolvedWalletId = walletId;
        if (resolvedWalletId == null || resolvedWalletId.isBlank()) {
            var target = walletGrpcClient.getWalletByUserId(userId);
            if (!target.isFound()) {
                throw new IllegalArgumentException("Không tìm thấy ví của người dùng: " + userId);
            }
            resolvedWalletId = target.getWalletId();
        }

        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "dep:" + UUID.randomUUID();

        // Guard idempotency
        String lockKey = "saga:deposit:idempotency:" + actualIdemKey;
        Boolean acquired = redisTemplate.opsForValue()
                .setIfAbsent(lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        if (Boolean.FALSE.equals(acquired)) {
            return transactionRepository.findByIdempotencyKey(actualIdemKey)
                    .map(this::toContext)
                    .orElseThrow(() -> new IllegalStateException("Yêu cầu nạp tiền đang được xử lý"));
        }

        SagaContext ctx = new SagaContext();
        ctx.setIdempotencyKey(actualIdemKey);
        ctx.setTargetUserId(userId);
        ctx.setTargetWalletId(resolvedWalletId);
        ctx.setAmount(amount);
        ctx.setCurrency(currency != null ? currency : "VND");
        ctx.setNote("Nạp tiền vào ví");

        String transactionCode = "DEP_" + UUID.randomUUID().toString().substring(0, 10).toUpperCase();
        final String finalWalletId = resolvedWalletId;
        Transaction tx;
        try {
            tx = executeInTx(() -> {
                Transaction t = Transaction.builder()
                        .transactionCode(transactionCode)
                        .targetWalletId(finalWalletId)
                        .receiverId(userId)
                        .amount(amount)
                        .fee(0L)
                        .currency(currency != null ? currency : "VND")
                        .type("DEPOSIT")
                        .status("INITIATED")
                        .idempotencyKey(actualIdemKey)
                        .note("Nạp tiền vào ví")
                        .build();
                return transactionRepository.save(t);
            });
        } catch (Exception e) {
            redisTemplate.delete(lockKey);
            if (e instanceof RuntimeException re) throw re;
            throw new IllegalStateException("Nạp tiền khởi tạo thất bại: " + e.getMessage(), e);
        }
        ctx.setTransactionId(tx.getId());
        ctx.setTransactionCode(transactionCode);

        // CHECK_RISK trước khi cộng tiền ví
        enforceOrShadowRiskCheck(tx.getId(), userId, resolvedWalletId, amount, ctx.getCurrency(), "TOPUP");

        // Credit ví (gRPC ngoài DB transaction)
        WalletBalanceResult credit = walletGrpcClient.credit(
                resolvedWalletId, amount, tx.getId(), actualIdemKey + ":credit");
        if (!credit.isSuccess()) {
            executeInTx(() -> {
                tx.setStatus("FAILED");
                transactionRepository.save(tx);
            });
            ctx.failed("Nạp tiền thất bại: " + credit.getErrorMessage());
            throw new IllegalStateException("Nạp tiền thất bại: " + credit.getErrorMessage());
        }

        executeInTx(() -> {
            tx.setStatus("SUCCESS");
            tx.setTargetBalanceAfter(credit.getBalanceAfter());
            transactionRepository.save(tx);

            // Outbox event
            com.fintech.wallet.domain.event.TransactionEvent completedEvent = event(ctx, "SUCCESS");
            completedEvent.setTransactionId(tx.getId());
            completedEvent.setType("DEPOSIT");
            OutboxEvent outbox = OutboxEvent.pending(
                    "Transaction", tx.getId(), "TransactionCompletedEvent", serialize(completedEvent));
            outboxEventRepository.save(outbox);
        });

        ctx.setTargetBalanceAfter(String.valueOf(credit.getBalanceAfter()));
        ctx.succeeded();

        return ctx;
    }

    /**
     * Rút tiền từ ví người dùng về tài khoản ngân hàng (User Withdraw).
     */
    public SagaContext withdraw(String userId, String walletId, Long amount, String currency, String bankAccountId, String idempotencyKey) {
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Số tiền rút phải lớn hơn 0");
        }

        String resolvedWalletId = walletId;
        if (resolvedWalletId == null || resolvedWalletId.isBlank()) {
            var source = walletGrpcClient.getWalletByUserId(userId);
            if (!source.isFound()) {
                throw new IllegalArgumentException("Không tìm thấy ví của người dùng: " + userId);
            }
            resolvedWalletId = source.getWalletId();
        }

        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "wdr:" + UUID.randomUUID();

        // Guard idempotency
        String lockKey = "saga:withdraw:idempotency:" + actualIdemKey;
        Boolean acquired = redisTemplate.opsForValue()
                .setIfAbsent(lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        if (Boolean.FALSE.equals(acquired)) {
            return transactionRepository.findByIdempotencyKey(actualIdemKey)
                    .map(this::toContext)
                    .orElseThrow(() -> new IllegalStateException("Yêu cầu rút tiền đang được xử lý"));
        }

        SagaContext ctx = new SagaContext();
        ctx.setIdempotencyKey(actualIdemKey);
        ctx.setSourceUserId(userId);
        ctx.setSourceWalletId(resolvedWalletId);
        ctx.setAmount(amount);
        ctx.setCurrency(currency != null ? currency : "VND");
        ctx.setNote("Rút tiền về tài khoản ngân hàng: " + bankAccountId);

        String transactionCode = "WDR_" + UUID.randomUUID().toString().substring(0, 10).toUpperCase();
        final String finalSourceWalletId = resolvedWalletId;
        Transaction tx;
        try {
            tx = executeInTx(() -> {
                Transaction t = Transaction.builder()
                        .transactionCode(transactionCode)
                        .sourceWalletId(finalSourceWalletId)
                        .senderId(userId)
                        .amount(amount)
                        .fee(0L)
                        .currency(currency != null ? currency : "VND")
                        .type("WITHDRAWAL")
                        .status("INITIATED")
                        .idempotencyKey(actualIdemKey)
                        .note("Rút tiền về tài khoản: " + bankAccountId)
                        .build();
                return transactionRepository.save(t);
            });
        } catch (Exception e) {
            redisTemplate.delete(lockKey);
            if (e instanceof RuntimeException re) throw re;
            throw new IllegalStateException("Rút tiền khởi tạo thất bại: " + e.getMessage(), e);
        }
        ctx.setTransactionId(tx.getId());
        ctx.setTransactionCode(transactionCode);

        // CHECK_RISK trước khi trừ tiền ví
        enforceOrShadowRiskCheck(tx.getId(), userId, resolvedWalletId, amount, ctx.getCurrency(), "WITHDRAWAL");

        // Debit ví (gRPC ngoài DB transaction)
        WalletBalanceResult debit = walletGrpcClient.debit(
                resolvedWalletId, amount, tx.getId(), actualIdemKey + ":debit");
        if (!debit.isSuccess()) {
            executeInTx(() -> {
                tx.setStatus("FAILED");
                transactionRepository.save(tx);
            });
            ctx.failed("Rút tiền thất bại: " + (debit.getErrorMessage() != null ? debit.getErrorMessage() : debit.getErrorCode()));
            throw new IllegalArgumentException(debit.getErrorMessage() != null ? debit.getErrorMessage() : "Số dư ví không đủ để rút tiền");
        }

        executeInTx(() -> {
            tx.setStatus("SUCCESS");
            tx.setSourceBalanceAfter(debit.getBalanceAfter());
            transactionRepository.save(tx);

            // Outbox event
            com.fintech.wallet.domain.event.TransactionEvent completedEvent = event(ctx, "SUCCESS");
            completedEvent.setTransactionId(tx.getId());
            completedEvent.setType("WITHDRAWAL");
            OutboxEvent outbox = OutboxEvent.pending(
                    "Transaction", tx.getId(), "TransactionCompletedEvent", serialize(completedEvent));
            outboxEventRepository.save(outbox);
        });

        ctx.setSourceBalanceAfter(String.valueOf(debit.getBalanceAfter()));
        ctx.succeeded();

        return ctx;
    }

    /**
     * Giải ngân khoản vay từ lending-service qua Wallet gRPC + Transactional Outbox (RabbitMQ + Kafka).
     */
    public SagaContext disburseLoan(String contractNumber, String userId, String walletId,
                                    Long amount, String currency, String idempotencyKey, String note) {
        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "idem:loan:disb:" + contractNumber;
        return executeWalletCreditCore(
                "LND_",
                "LOAN_DISBURSEMENT",
                "saga:loan:disb:",
                "Giải ngân khoản vay " + contractNumber,
                userId,
                walletId,
                amount,
                currency,
                actualIdemKey,
                note);
    }

    /**
     * Cộng tiền / hoàn tiền cho các dịch vụ polyglot (SWIFT refund, VAS auto-refund).
     */
    public SagaContext executeExternalCredit(String referenceCode, String userId, String walletId,
                                             Long amount, String txType, String currency,
                                             String idempotencyKey, String note) {
        String resolvedType = (txType != null && !txType.isBlank()) ? txType.trim().toUpperCase() : "EXTERNAL_REFUND";
        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "idem:ext:credit:" + referenceCode + ":" + UUID.randomUUID();
        return executeWalletCreditCore(
                "EXTC_",
                resolvedType,
                "saga:ext:credit:",
                "Hoàn tiền / ghi có giao dịch " + referenceCode,
                userId,
                walletId,
                amount,
                currency,
                actualIdemKey,
                note);
    }

    /**
     * Thu nợ / tất toán khoản vay từ lending-service qua Wallet gRPC + Transactional Outbox.
     */
    public SagaContext repayLoan(String contractNumber, String userId, String walletId,
                                 Long amount, Long fee, String repaymentType,
                                 String currency, String idempotencyKey, String note) {
        String txType = (repaymentType != null && !repaymentType.isBlank()) ? repaymentType : "LOAN_REPAYMENT";
        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "idem:loan:repay:" + contractNumber + ":" + UUID.randomUUID();
        return executeWalletDebitCore(
                "LNR_",
                txType,
                "saga:loan:repay:",
                "Thu nợ khoản vay " + contractNumber,
                userId,
                walletId,
                amount,
                fee,
                currency,
                actualIdemKey,
                note);
    }

    /**
     * Trừ tiền ví VND cho các dịch vụ polyglot (Chuyển tiền quốc tế SWIFT/FX, Vé máy bay/BHXH/VAS).
     */
    public SagaContext executeExternalDebit(String referenceCode, String userId, String walletId,
                                            Long amount, Long fee, String txType, String currency,
                                            String idempotencyKey, String note) {
        String resolvedType = (txType != null && !txType.isBlank()) ? txType.trim().toUpperCase() : "EXTERNAL_DEBIT";
        String actualIdemKey = (idempotencyKey != null && !idempotencyKey.isBlank())
                ? idempotencyKey
                : "idem:ext:debit:" + referenceCode + ":" + UUID.randomUUID();
        return executeWalletDebitCore(
                "EXTD_",
                resolvedType,
                "saga:ext:debit:",
                "Thanh toán dịch vụ " + referenceCode,
                userId,
                walletId,
                amount,
                fee,
                currency,
                actualIdemKey,
                note);
    }

    private SagaContext executeWalletCreditCore(
            String txPrefix, String txType, String redisLockPrefix, String defaultNote,
            String userId, String walletId, Long amount, String currency,
            String actualIdemKey, String note) {
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Số tiền ghi có/giải ngân phải lớn hơn 0");
        }
        String resolvedWalletId = resolveWalletIdOrThrow(userId, walletId);

        String lockKey = redisLockPrefix + actualIdemKey;
        Boolean acquired = redisTemplate.opsForValue()
                .setIfAbsent(lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        if (Boolean.FALSE.equals(acquired)) {
            return transactionRepository.findByIdempotencyKey(actualIdemKey)
                    .map(this::toContext)
                    .orElseThrow(() -> new IllegalStateException("Yêu cầu ghi có đang được xử lý"));
        }

        java.util.Optional<Transaction> existingTx = transactionRepository.findByIdempotencyKey(actualIdemKey);
        if (existingTx.isPresent() && "SUCCESS".equals(existingTx.get().getStatus())) {
            return toContext(existingTx.get());
        }

        SagaContext ctx = new SagaContext();
        ctx.setIdempotencyKey(actualIdemKey);
        ctx.setTargetUserId(userId);
        ctx.setTargetWalletId(resolvedWalletId);
        ctx.setAmount(amount);
        ctx.setFee(0L);
        ctx.setCurrency(currency != null && !currency.isBlank() ? currency : "VND");
        ctx.setNote(note != null ? note : defaultNote);

        String txCode = txPrefix + UUID.randomUUID().toString().substring(0, 10).toUpperCase();
        Transaction tx;
        try {
            tx = executeInTx(() -> transactionRepository.save(Transaction.builder()
                    .transactionCode(txCode)
                    .targetWalletId(resolvedWalletId)
                    .receiverId(userId)
                    .amount(amount)
                    .fee(0L)
                    .currency(ctx.getCurrency())
                    .type(txType)
                    .status("INITIATED")
                    .idempotencyKey(actualIdemKey)
                    .note(ctx.getNote())
                    .build()));
        } catch (Exception e) {
            redisTemplate.delete(lockKey);
            if (e instanceof RuntimeException re) throw re;
            throw new IllegalStateException("Khởi tạo giao dịch ghi có thất bại: " + e.getMessage(), e);
        }
        ctx.setTransactionId(tx.getId());
        ctx.setTransactionCode(txCode);

        WalletBalanceResult credit = walletGrpcClient.credit(
                resolvedWalletId, amount, tx.getId(), actualIdemKey + ":credit");
        if (!credit.isSuccess()) {
            executeInTx(() -> {
                tx.setStatus("FAILED");
                tx.setFailureReason(credit.getErrorMessage());
                transactionRepository.save(tx);
            });
            redisTemplate.delete(lockKey);
            throw new IllegalStateException("Ghi có vào ví thất bại: " + credit.getErrorMessage());
        }

        ctx.setTargetBalanceAfter(String.valueOf(credit.getBalanceAfter()));
        executeInTx(() -> {
            tx.setStatus("SUCCESS");
            tx.setTargetBalanceAfter(credit.getBalanceAfter());
            transactionRepository.save(tx);

            com.fintech.wallet.domain.event.TransactionEvent completedEvent = event(ctx, "SUCCESS");
            completedEvent.setTransactionId(tx.getId());
            completedEvent.setType(txType);
            outboxEventRepository.save(OutboxEvent.pending(
                    "Transaction", tx.getId(), "TransactionCompletedEvent", serialize(completedEvent)));
        });

        ctx.succeeded();
        return ctx;
    }

    private SagaContext executeWalletDebitCore(
            String txPrefix, String txType, String redisLockPrefix, String defaultNote,
            String userId, String walletId, Long amount, Long fee, String currency,
            String actualIdemKey, String note) {
        if (amount == null || amount <= 0) {
            throw new IllegalArgumentException("Số tiền thanh toán/thu nợ phải lớn hơn 0");
        }
        String resolvedWalletId = resolveWalletIdOrThrow(userId, walletId);

        String lockKey = redisLockPrefix + actualIdemKey;
        Boolean acquired = redisTemplate.opsForValue()
                .setIfAbsent(lockKey, "1", java.time.Duration.ofSeconds(IDEMPOTENCY_TTL_SECONDS));
        if (Boolean.FALSE.equals(acquired)) {
            return transactionRepository.findByIdempotencyKey(actualIdemKey)
                    .map(this::toContext)
                    .orElseThrow(() -> new IllegalStateException("Yêu cầu trừ tiền đang được xử lý"));
        }

        java.util.Optional<Transaction> existingTx = transactionRepository.findByIdempotencyKey(actualIdemKey);
        if (existingTx.isPresent() && "SUCCESS".equals(existingTx.get().getStatus())) {
            return toContext(existingTx.get());
        }

        SagaContext ctx = new SagaContext();
        ctx.setIdempotencyKey(actualIdemKey);
        ctx.setSourceUserId(userId);
        ctx.setSourceWalletId(resolvedWalletId);
        ctx.setAmount(amount);
        ctx.setFee(fee != null ? fee : 0L);
        ctx.setCurrency(currency != null && !currency.isBlank() ? currency : "VND");
        ctx.setNote(note != null ? note : defaultNote);

        String txCode = txPrefix + UUID.randomUUID().toString().substring(0, 10).toUpperCase();
        Transaction tx;
        try {
            tx = executeInTx(() -> transactionRepository.save(Transaction.builder()
                    .transactionCode(txCode)
                    .sourceWalletId(resolvedWalletId)
                    .senderId(userId)
                    .amount(amount)
                    .fee(ctx.getFee())
                    .currency(ctx.getCurrency())
                    .type(txType)
                    .status("INITIATED")
                    .idempotencyKey(actualIdemKey)
                    .note(ctx.getNote())
                    .build()));
        } catch (Exception e) {
            redisTemplate.delete(lockKey);
            if (e instanceof RuntimeException re) throw re;
            throw new IllegalStateException("Khởi tạo giao dịch trừ tiền thất bại: " + e.getMessage(), e);
        }
        ctx.setTransactionId(tx.getId());
        ctx.setTransactionCode(txCode);

        WalletBalanceResult debit = walletGrpcClient.debit(
                resolvedWalletId, amount, tx.getId(), actualIdemKey + ":debit");
        if (!debit.isSuccess()) {
            executeInTx(() -> {
                tx.setStatus("FAILED");
                tx.setFailureReason(debit.getErrorMessage());
                transactionRepository.save(tx);
            });
            redisTemplate.delete(lockKey);
            throw new IllegalArgumentException(debit.getErrorMessage() != null ? debit.getErrorMessage() : "Số dư ví không đủ");
        }

        ctx.setSourceBalanceAfter(String.valueOf(debit.getBalanceAfter()));
        executeInTx(() -> {
            tx.setStatus("SUCCESS");
            tx.setSourceBalanceAfter(debit.getBalanceAfter());
            transactionRepository.save(tx);

            com.fintech.wallet.domain.event.TransactionEvent completedEvent = event(ctx, "SUCCESS");
            completedEvent.setTransactionId(tx.getId());
            completedEvent.setType(txType);
            if (ctx.getFee() != null && ctx.getFee() > 0) {
                completedEvent.setFeeAmount(java.math.BigDecimal.valueOf(ctx.getFee()));
            }
            outboxEventRepository.save(OutboxEvent.pending(
                    "Transaction", tx.getId(), "TransactionCompletedEvent", serialize(completedEvent)));
        });

        ctx.succeeded();
        return ctx;
    }

    private String resolveWalletIdOrThrow(String userId, String walletId) {
        if (walletId != null && !walletId.isBlank()) {
            return walletId.trim();
        }
        return lookupCachedWalletId(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy ví của người dùng: " + userId));
    }

    private java.util.Optional<String> lookupCachedWalletId(String userId) {
        if (userId == null || userId.isBlank()) {
            return java.util.Optional.empty();
        }
        String key = userId.trim();
        long now = System.currentTimeMillis();
        CachedWalletId cached = walletIdCache.get(key);
        if (cached != null && cached.expiresAtMs() > now) {
            return java.util.Optional.of(cached.walletId());
        }
        var wallet = walletGrpcClient.getWalletByUserId(key);
        if (wallet != null && wallet.isFound() && wallet.getWalletId() != null && !wallet.getWalletId().isBlank()) {
            if (walletIdCache.size() >= WALLET_CACHE_MAX_SIZE) {
                walletIdCache.clear();
            }
            walletIdCache.put(key, new CachedWalletId(wallet.getWalletId(), now + WALLET_CACHE_TTL_MS));
            return java.util.Optional.of(wallet.getWalletId());
        }
        return java.util.Optional.empty();
    }

    /* ---------- Private steps ---------- */

    private void enforceOrShadowRiskCheck(
            String txRef, String userId, String walletId, Long amount, String currency, String txType) {
        if (riskCheckPort == null || "off".equalsIgnoreCase(riskMode)) {
            return;
        }
        boolean enforce = "enforce".equalsIgnoreCase(riskMode);
        boolean shadow = !enforce;

        RiskCheckPort.RiskCheckCommand cmd = new RiskCheckPort.RiskCheckCommand(
                txRef,
                txRef,
                userId,
                walletId,
                amount != null ? amount : 0L,
                currency != null ? currency : "VND",
                txType,
                "APP",
                "TIER_2",
                shadow
        );

        if (shadow && shadowRiskAsync) {
            // Shadow mode chỉ ghi log quan sát, không chặn giao dịch -> chạy bất đồng bộ để không tăng p95/p99
            CompletableFuture.runAsync(() -> executeShadowRisk(cmd), SAGA_ASYNC_EXECUTOR);
            return;
        }

        if (shadow) {
            executeShadowRisk(cmd);
            return;
        }

        RiskCheckPort.RiskCheckResult result;
        try {
            result = riskCheckPort.checkRisk(cmd);
        } catch (RuntimeException ex) {
            throw new IllegalStateException("Kiểm tra rủi ro/hạn mức thất bại (fail-closed): " + ex.getMessage(), ex);
        }

        if (result == null) {
            throw new IllegalStateException("Không nhận được phản hồi kiểm tra rủi ro (fail-closed)");
        }
        if (result.rpcError()) {
            throw new IllegalStateException("Dịch vụ kiểm tra hạn mức rủi ro không khả dụng (fail-closed): " + result.message());
        }
        if ("BLOCK".equalsIgnoreCase(result.decision())) {
            throw new IllegalArgumentException("Giao dịch bị chặn bởi kiểm soát rủi ro/hạn mức: "
                    + String.join(", ", result.reasonCodes()));
        }
        if ("REVIEW".equalsIgnoreCase(result.decision()) && blockOnReview) {
            throw new IllegalStateException("Giao dịch cần kiểm tra thủ công (REVIEW): "
                    + String.join(", ", result.reasonCodes()));
        }
        if ("REVIEW".equalsIgnoreCase(result.decision())) {
            log.warn("RISK_ENFORCE_REVIEW txRef={} userId={} reasons={}", txRef, userId, result.reasonCodes());
        }
    }

    private void executeShadowRisk(RiskCheckPort.RiskCheckCommand cmd) {
        try {
            RiskCheckPort.RiskCheckResult result = riskCheckPort.checkRisk(cmd);
            if (result != null) {
                log.info("RISK_SHADOW txRef={} userId={} type={} amount={} decision={} score={} reasons={} rpcError={}",
                        cmd.transactionId(), cmd.userId(), cmd.transactionType(), cmd.amountVnd(),
                        result.decision(), result.score(), result.reasonCodes(), result.rpcError());
            }
        } catch (RuntimeException ex) {
            log.warn("RISK_SHADOW exception ignored txRef={} err={}", cmd.transactionId(), ex.getMessage());
        }
    }

    private void resolveWallets(SagaContext ctx) {
        CompletableFuture<java.util.Optional<String>> srcFuture = CompletableFuture.supplyAsync(
                () -> lookupCachedWalletId(ctx.getSourceUserId()), SAGA_ASYNC_EXECUTOR);
        CompletableFuture<java.util.Optional<String>> tgtFuture = CompletableFuture.supplyAsync(
                () -> lookupCachedWalletId(ctx.getTargetUserId()), SAGA_ASYNC_EXECUTOR);

        String sourceWalletId = srcFuture.join()
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy ví của người gửi: " + ctx.getSourceUserId()));
        String targetWalletId = tgtFuture.join()
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy ví của người nhận: " + ctx.getTargetUserId()));

        ctx.setSourceWalletId(sourceWalletId);
        ctx.setTargetWalletId(targetWalletId);

        if (ctx.getSourceWalletId().equals(ctx.getTargetWalletId())) {
            throw new IllegalArgumentException("Không thể tự chuyển tiền cho chính mình");
        }
    }

    private Transaction createTransactionAndOutbox(SagaContext ctx, String status, String eventType) {
        String transactionCode = "TXN_" + UUID.randomUUID().toString().substring(0, 12).toUpperCase();
        Transaction tx = Transaction.builder()
                .transactionCode(transactionCode)
                .sourceWalletId(ctx.getSourceWalletId())
                .targetWalletId(ctx.getTargetWalletId())
                .senderId(ctx.getSourceUserId())
                .receiverId(ctx.getTargetUserId())
                .amount(ctx.getAmount())
                .fee(ctx.getFee() != null ? ctx.getFee() : 0L)
                .currency(ctx.getCurrency())
                .type("TRANSFER")
                .status(status)
                .idempotencyKey(ctx.getIdempotencyKey())
                .note(ctx.getNote())
                .build();
        tx = transactionRepository.save(tx);

        // Payload phải mang đầy đủ dữ liệu (amount, ví nguồn/đích, user...).
        // Trước đây serialize event rỗng nên consumer nhận event INITIATED không có amount.
        com.fintech.wallet.domain.event.TransactionEvent initEvent = event(ctx, status);
        initEvent.setTransactionId(tx.getId());
        OutboxEvent outbox = OutboxEvent.pending(
                "Transaction", tx.getId(), eventType, serialize(initEvent));
        outboxEventRepository.save(outbox);
        return tx;
    }

    private void updateTransactionStatus(String transactionId, String status,
                                         Long sourceBalanceAfter, Long targetBalanceAfter) {
        transactionRepository.findById(transactionId).ifPresent(tx -> {
            tx.setStatus(status);
            if (sourceBalanceAfter != null) {
                tx.setSourceBalanceAfter(sourceBalanceAfter);
            }
            if (targetBalanceAfter != null) {
                tx.setTargetBalanceAfter(targetBalanceAfter);
            }
            if (!status.startsWith("PENDING_")) {
                tx.setFailureReason(null);
            }
            transactionRepository.save(tx);
        });
    }

    private void completeTransaction(SagaContext ctx) {
        transactionRepository.findById(ctx.getTransactionId()).ifPresent(tx -> {
            tx.setStatus("SUCCESS");
            tx.setFailureReason(null);
            tx.setSourceBalanceAfter(toLong(ctx.getSourceBalanceAfter()));
            tx.setTargetBalanceAfter(toLong(ctx.getTargetBalanceAfter()));
            transactionRepository.save(tx);
        });
        outboxEventRepository.save(OutboxEvent.pending(
                "Transaction", ctx.getTransactionId(), "TransactionCompletedEvent",
                serialize(event(ctx, "SUCCESS"))));
    }

    private SagaContext handleDebitFailure(SagaContext ctx, String errorCode, String errorMessage) {
        ctx.failed(errorMessage != null ? errorMessage : errorCode);
        markTransactionFailed(ctx.getTransactionId(), errorMessage != null ? errorMessage : errorCode);
        outboxEventRepository.save(OutboxEvent.pending(
                "Transaction", ctx.getTransactionId(), "TransactionFailedEvent",
                serialize(event(ctx, "FAILED"))));
        return ctx;
    }

    /**
     * Auto-Reversal: hoàn tiền số dư đã bị trừ về ví người gửi khi Credit thất bại.
     */
    private SagaContext autoReverse(SagaContext ctx, String reason) {
        if (ctx.isReversed()) {
            return ctx;
        }
        markPending(ctx, "PENDING_REVERSAL", reason);
        // Gọi gRPC Credit hoàn tiền vào ví người gửi (dùng amount + fee)
        Long refundAmount = ctx.getAmount() + (ctx.getFee() != null ? ctx.getFee() : 0L);
        WalletBalanceResult refund = walletGrpcClient.credit(
                ctx.getSourceWalletId(), refundAmount, ctx.getTransactionId() + ":reversal", ctx.getIdempotencyKey() + ":reversal");

        if (!refund.isSuccess() && isUnknownWalletOutcome(refund.getErrorCode())) {
            return markPending(ctx, "PENDING_REVERSAL", reason);
        } else if (refund.isSuccess()) {
            if (refund.getBalanceAfter() != null) {
                ctx.setSourceBalanceAfter(String.valueOf(refund.getBalanceAfter()));
            }

            executeInTx(() -> {
                transactionRepository.findById(ctx.getTransactionId()).ifPresent(tx -> {
                    tx.setStatus("REVERSED");
                    tx.setFailureReason(reason);
                    tx.setSourceBalanceAfter(toLong(ctx.getSourceBalanceAfter()));
                    transactionRepository.save(tx);
                });
                outboxEventRepository.save(OutboxEvent.pending(
                        "Transaction", ctx.getTransactionId(), "TransactionReversedEvent",
                        serialize(event(ctx, "REVERSED"))));
            });
            ctx.reversed();
        } else {
            String reversalError = reason + " | Hoàn tiền thất bại: " + (refund.getErrorMessage() != null ? refund.getErrorMessage() : refund.getErrorCode());
            log.error("CRITICAL: Auto-reversal failed for transaction {}: {}", ctx.getTransactionId(), reversalError);
            executeInTx(() -> {
                transactionRepository.findById(ctx.getTransactionId()).ifPresent(tx -> {
                    tx.setStatus("REVERSAL_FAILED");
                    tx.setFailureReason(reversalError);
                    transactionRepository.save(tx);
                });
                outboxEventRepository.save(OutboxEvent.pending(
                        "Transaction", ctx.getTransactionId(), "TransactionReversalFailedEvent",
                        serialize(event(ctx, "REVERSAL_FAILED"))));
            });
            ctx.failed(reversalError);
        }
        return ctx;
    }

    private void markTransactionFailed(String transactionId, String reason) {
        transactionRepository.findById(transactionId).ifPresent(tx -> {
            tx.setStatus("FAILED");
            tx.setFailureReason(reason);
            transactionRepository.save(tx);
        });
    }

    /* ---------- Helpers ---------- */

    private com.fintech.wallet.domain.event.TransactionEvent event(SagaContext ctx, String status) {
        com.fintech.wallet.domain.event.TransactionEvent evt = new com.fintech.wallet.domain.event.TransactionEvent();
        evt.setEventId(UUID.randomUUID().toString());
        evt.setTransactionId(ctx.getTransactionId());
        evt.setType("TRANSFER");
        evt.setStatus(status);
        evt.setSourceWalletId(ctx.getSourceWalletId());
        evt.setTargetWalletId(ctx.getTargetWalletId());
        evt.setSourceUserId(ctx.getSourceUserId());
        evt.setTargetUserId(ctx.getTargetUserId());
        evt.setAmount(java.math.BigDecimal.valueOf(ctx.getAmount()));
        evt.setCurrency(ctx.getCurrency());
        evt.setNote(ctx.getNote());
        evt.setSourceBalanceAfter(toBigDecimal(ctx.getSourceBalanceAfter()));
        evt.setTargetBalanceAfter(toBigDecimal(ctx.getTargetBalanceAfter()));
        evt.setOccurredAt(Instant.now());
        return evt;
    }

    private java.math.BigDecimal toBigDecimal(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return new java.math.BigDecimal(value);
        } catch (NumberFormatException e) {
            return null;
        }
    }

    private Long toLong(String value) {
        java.math.BigDecimal parsed = toBigDecimal(value);
        return parsed != null ? parsed.longValue() : null;
    }

    private String serialize(Object obj) {
        try {
            return objectMapper.writeValueAsString(obj);
        } catch (Exception e) {
            throw new IllegalStateException("Không thể serialize sự kiện outbox", e);
        }
    }

    private SagaContext toContext(Transaction tx) {
        SagaContext ctx = new SagaContext();
        ctx.setTransactionId(tx.getId());
        ctx.setTransactionCode(tx.getTransactionCode());
        ctx.setSourceWalletId(tx.getSourceWalletId());
        ctx.setTargetWalletId(tx.getTargetWalletId());
        ctx.setSourceUserId(tx.getSenderId());
        ctx.setTargetUserId(tx.getReceiverId());
        ctx.setAmount(tx.getAmount());
        ctx.setCurrency(tx.getCurrency());
        ctx.setStatus(tx.getStatus());
        ctx.setIdempotencyKey(tx.getIdempotencyKey());
        ctx.setFee(tx.getFee());
        ctx.setNote(tx.getNote());
        ctx.setFailureReason(tx.getFailureReason());
        ctx.setSourceBalanceAfter(tx.getSourceBalanceAfter() != null ? String.valueOf(tx.getSourceBalanceAfter()) : null);
        ctx.setTargetBalanceAfter(tx.getTargetBalanceAfter() != null ? String.valueOf(tx.getTargetBalanceAfter()) : null);
        return ctx;
    }
}
