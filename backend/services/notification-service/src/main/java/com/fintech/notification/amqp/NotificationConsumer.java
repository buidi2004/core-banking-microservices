package com.fintech.notification.amqp;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.notification.config.RabbitMqConfig;
import com.fintech.notification.entity.Notification;
import com.fintech.notification.notification.EventIdempotencyStore;
import com.fintech.notification.notification.FcmPushSender;
import com.fintech.notification.notification.NotificationPayload;
import com.fintech.notification.notification.UserPhoneResolver;
import com.fintech.notification.notification.WebSocketNotifier;
import com.fintech.notification.service.NotificationService;
import com.fintech.common.audit.AuditEvent;
import com.fintech.notification.audit.AuditEventPublisher;
import com.fintech.wallet.domain.event.TransactionEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.text.NumberFormat;
import java.time.Instant;
import java.time.format.DateTimeFormatter;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

@Component
public class NotificationConsumer {

    private static final Logger log = LoggerFactory.getLogger(NotificationConsumer.class);

    private static final DateTimeFormatter TIME_FORMATTER =
            DateTimeFormatter.ofPattern("HH:mm dd/MM/yyyy").withZone(java.time.ZoneId.of("Asia/Ho_Chi_Minh"));
    private static final ThreadLocal<NumberFormat> VI_NUMBER_FORMAT =
            ThreadLocal.withInitial(() -> NumberFormat.getInstance(new Locale("vi", "VN")));

    private final EventIdempotencyStore idempotencyStore;
    private final NotificationService notificationService;
    private AuditEventPublisher auditEventPublisher;
    private final WebSocketNotifier webSocketNotifier;
    private final FcmPushSender fcmPushSender;
    private final UserPhoneResolver userPhoneResolver;
    private final ObjectMapper objectMapper;

    public NotificationConsumer(EventIdempotencyStore idempotencyStore,
                                NotificationService notificationService,
                                WebSocketNotifier webSocketNotifier,
                                FcmPushSender fcmPushSender,
                                UserPhoneResolver userPhoneResolver,
                                ObjectMapper objectMapper) {
        this.idempotencyStore = idempotencyStore;
        this.notificationService = notificationService;
        this.webSocketNotifier = webSocketNotifier;
        this.fcmPushSender = fcmPushSender;
        this.userPhoneResolver = userPhoneResolver;
        this.objectMapper = objectMapper;
    }

    @Autowired
    void setAuditEventPublisher(AuditEventPublisher auditEventPublisher) {
        this.auditEventPublisher = auditEventPublisher;
    }

    @RabbitListener(queues = RabbitMqConfig.QUEUE_NOTIFICATION)
    public void onTransactionEvent(TransactionEvent event) {
        if (event == null || event.getTransactionId() == null) {
            log.warn("Received empty transaction event, ignoring");
            return;
        }
        if (!idempotencyStore.markProcessed(event.getEventId())) {
            return;
        }

        String status = hasText(event.getStatus()) ? event.getStatus().toUpperCase() : "SUCCESS";
        if ("FAILED".equals(status)) {
            log.info("Skip notification for FAILED transaction txId={}", event.getTransactionId());
            return;
        }
        // Chỉ giao dịch thành công mới có bút toán ở ví đích. REVERSED chỉ hoàn tiền cho ví nguồn.
        boolean success = "SUCCESS".equals(status) || "COMPLETED".equals(status);
        boolean reversal = "REVERSED".equals(status);
        if (!success && !reversal) {
            // INITIATED / DEBITED / CREDITED... chưa phải trạng thái cuối -> chưa thông báo
            log.info("Skip notification for non-final status txId={} status={}",
                    event.getTransactionId(), status);
            return;
        }

        log.info("Processing transaction notification for txId={} type={} status={}",
                event.getTransactionId(), event.getType(), status);
        try {
            boolean sameWallet = isSameWallet(event);
            if (hasText(event.getSourceWalletId())) {
                // REVERSED: ví nguồn được hoàn tiền -> hiển thị dấu + (credit)
                dispatch(event, event.getSourceWalletId(), event.getSourceUserId(), event.getSourcePhone(),
                        !reversal, event.getTargetWalletId(), event.getTargetUserId(), event.getTargetPhone());
            }
            if (success && hasText(event.getTargetWalletId()) && !sameWallet) {
                dispatch(event, event.getTargetWalletId(), event.getTargetUserId(), event.getTargetPhone(),
                        false, event.getSourceWalletId(), event.getSourceUserId(), event.getSourcePhone());
            }
        } catch (Exception e) {
            log.error("Error processing notification for txId={}", event.getTransactionId(), e);
            idempotencyStore.forget(event.getEventId());
            throw new RuntimeException(e);
        }
    }

    private void dispatch(TransactionEvent event, String walletId, String userId, String phone,
                          boolean isDeduct, String counterpartyWalletId,
                          String counterpartyUserId, String counterpartyPhone) {
        boolean reversal = "REVERSED".equalsIgnoreCase(event.getStatus());
        String operation = reversal ? "Hoàn tiền" : operationType(event.getType(), isDeduct);
        BigDecimal displayAmount = displayAmount(event, isDeduct);
        BigDecimal balanceValue = reversal ? sourceBalance(event) : snapshotBalance(event, isDeduct);
        String amount = format(displayAmount);
        String balance = format(balanceValue);
        String currency = hasText(event.getCurrency()) ? event.getCurrency() : "VND";
        // Phân giải userId nếu chưa có để đảm bảo định danh đúng chủ tài khoản (cho FCM push & DB query)
        String resolvedUserId = hasText(userId) ? userId : userPhoneResolver.resolveUserIdByWalletId(walletId);
        if (!hasText(resolvedUserId)) {
            resolvedUserId = walletId;
        }

        // Hiển thị số điện thoại thật của chủ ví (tra từ identity-service, có cache).
        String recipient = hasText(phone) ? phone : userPhoneResolver.resolve(resolvedUserId);
        if (!hasText(recipient)) {
            recipient = userPhoneResolver.resolvePhoneByWalletId(walletId);
        }
        if (!hasText(recipient)) {
            recipient = walletId;
        }

        boolean isOverdraftLimit = "OVERDRAFT_LIMIT".equalsIgnoreCase(event.getType());
        String title = isOverdraftLimit ? "Hạn mức thấu chi: Cấp thành công" : ("Biến động số dư: " + operation);
        String sign = isDeduct ? "-" : "+";
        String resultLabel = reversal ? "GD hoàn tiền" : "GD thành công";
        StringBuilder body = new StringBuilder();
        if (isOverdraftLimit) {
            body.append(String.format("TK %s được cấp hạn mức tín dụng thấu chi: +%s %s. Tổng khả dụng mới: %s %s.",
                    recipient, amount, currency, balance, currency));
        } else {
            body.append(String.format("TK %s %s. PS: %s%s %s. SD: %s %s",
                    recipient, resultLabel, sign, amount, currency, balance, currency));

            String resolvedCounterpartyUserId = hasText(counterpartyUserId) ? counterpartyUserId
                    : (hasText(counterpartyWalletId) ? userPhoneResolver.resolveUserIdByWalletId(counterpartyWalletId) : null);
            String counterparty = hasText(counterpartyPhone) ? counterpartyPhone
                    : userPhoneResolver.resolve(resolvedCounterpartyUserId);
            if (!hasText(counterparty) && hasText(counterpartyWalletId)) {
                counterparty = userPhoneResolver.resolvePhoneByWalletId(counterpartyWalletId);
            }
            if (!hasText(counterparty)) {
                counterparty = counterpartyWalletId;
            }
            if (hasText(counterparty)) {
                body.append(isDeduct ? " - Đến: " : " - Từ: ").append(counterparty);
            }
        }
        if (hasText(event.getNote())) {
            body.append(" - ND: ").append(event.getNote());
        }
        String bodyText = body.toString();

        String payloadType = reversal ? "TRANSFER_IN" : payloadType(event.getType(), isDeduct);
        String status = hasText(event.getStatus()) ? event.getStatus().toUpperCase() : "SUCCESS";
        Instant occurredAt = event.getOccurredAt() != null ? event.getOccurredAt() : Instant.now();
        String formattedTime = TIME_FORMATTER.format(occurredAt);

        Map<String, String> data = buildData(event, walletId, payloadType, displayAmount, balanceValue,
                currency, title, bodyText, recipient, formattedTime);
        String dataPayload = writeJson(data);

        NotificationPayload payload = new NotificationPayload(
                event.getTransactionId(),
                event.getTransactionId(),
                payloadType,
                status,
                walletId,
                displayAmount,
                currency,
                balanceValue,
                currency,
                formattedTime,
                event.getNote(),
                title,
                bodyText,
                recipient,
                recipient,
                displayAmount,
                formattedTime
        );

        // Idempotency bền vững ở DB: chống trùng khi Rabbit + Kafka cùng giao 1 event
        // hoặc khi service restart / consumer replay sau khi mất in-memory cache.
        java.util.Optional<com.fintech.notification.entity.Notification> existingOpt = java.util.Optional.empty();
        try {
            existingOpt = notificationService.findByUserAndTransaction(
                    resolvedUserId, event.getTransactionId(), status);
        } catch (Exception e) {
            log.warn("Cannot check notification duplicate for userId={} txId={}: {}",
                    resolvedUserId, event.getTransactionId(), e.getMessage());
        }

        if (existingOpt.isPresent()) {
            com.fintech.notification.entity.Notification existing = existingOpt.get();
            boolean isRicher = (hasText(event.getNote()) && (existing.getBody() == null || !existing.getBody().contains(event.getNote())))
                    || ("TRANSFER".equalsIgnoreCase(event.getType()) && (existing.getTitle() != null && !existing.getTitle().toLowerCase().contains("chuyển tiền")))
                    || (event.getTargetBalanceAfter() != null && (existing.getBody() == null || existing.getBody().contains("SD: 0 VND")));
            if (isRicher) {
                existing.setTitle(title);
                existing.setBody(bodyText);
                existing.setDataPayload(dataPayload);
                notificationService.save(existing);
                webSocketNotifier.pushToWallet(walletId, payload);
                if (hasText(resolvedUserId)) {
                    webSocketNotifier.pushToUser(resolvedUserId, payload);
                }
                webSocketNotifier.pushToAdmin(payload);
                fcmPushSender.sendPushNotification(resolvedUserId, title, bodyText, data);
                log.info("Enriched existing notification with richer event details: userId={} txId={}", resolvedUserId, event.getTransactionId());
            } else {
                log.info("Duplicate notification skipped: userId={} txId={}", resolvedUserId, event.getTransactionId());
            }
            return;
        }

        try {
            notificationService.save(Notification.create(resolvedUserId, "BALANCE", title, bodyText, "FCM", dataPayload));
        } catch (Exception e) {
            log.error("Failed to persist notification for userId={} walletId={}", resolvedUserId, walletId, e);
        }

        // Đẩy WebSocket STOMP cho app người dùng ngay sau khi lưu DB, trước Kafka audit và FCM
        webSocketNotifier.pushToWallet(walletId, payload);
        if (hasText(resolvedUserId)) {
            webSocketNotifier.pushToUser(resolvedUserId, payload);
        }
        webSocketNotifier.pushToAdmin(payload);

        if (auditEventPublisher != null) {
            try {
                auditEventPublisher.publish(new AuditEvent(
                        java.util.UUID.randomUUID(), java.time.Instant.now(), "notification-service",
                        "NOTIFICATION_CREATED", "NOTIFICATION", resolvedUserId, null, null, null,
                        event.getTransactionId(), null, null, null, null, null));
            } catch (Exception e) {
                log.warn("Failed to publish audit event for notification txId={}: {}",
                        event.getTransactionId(), e.getMessage());
            }
        }

        fcmPushSender.sendPushNotification(resolvedUserId, title, bodyText, data);
    }

    private String writeJson(Map<String, String> data) {
        try {
            return objectMapper.writeValueAsString(data);
        } catch (Exception e) {
            log.error("Failed to serialize notification data payload", e);
            return "{}";
        }
    }

    private Map<String, String> buildData(TransactionEvent event, String walletId, String payloadType,
                                          BigDecimal displayAmount, BigDecimal balanceValue,
                                          String currency, String title, String body,
                                          String accountNumber, String formattedTime) {
        Map<String, String> data = new HashMap<>();
        data.put("transactionId", nullSafe(event.getTransactionId()));
        data.put("type", payloadType);
        data.put("status", hasText(event.getStatus()) ? event.getStatus().toUpperCase() : "SUCCESS");
        data.put("walletId", nullSafe(walletId));
        data.put("transactionAmount", displayAmount != null ? displayAmount.toPlainString() : "0");
        data.put("amount", displayAmount != null ? displayAmount.toPlainString() : "0");
        data.put("currency", currency);
        data.put("transactionCurrency", currency);
        data.put("newBalance", balanceValue != null ? balanceValue.toPlainString() : "0");
        data.put("timestamp", (event.getOccurredAt() != null ? event.getOccurredAt() : Instant.now()).toString());
        data.put("note", nullSafe(event.getNote()));
        data.put("title", title);
        data.put("body", body);
        data.put("accountNumber", nullSafe(accountNumber));
        data.put("phoneNumber", nullSafe(accountNumber));
        data.put("formattedTime", nullSafe(formattedTime));
        return data;
    }

    /** Số dư ví nguồn sau khi được hoàn tiền (dùng cho notification REVERSED). */
    private BigDecimal sourceBalance(TransactionEvent event) {
        return event.getSourceBalanceAfter() != null ? event.getSourceBalanceAfter() : BigDecimal.ZERO;
    }

    private boolean isSameWallet(TransactionEvent event) {
        return hasText(event.getSourceWalletId())
                && event.getSourceWalletId().equals(event.getTargetWalletId());
    }

    private String operationType(String type, boolean isDeduct) {
        if (type == null) {
            return "Giao dịch";
        }
        switch (type.toUpperCase()) {
            case "TRANSFER":
                return isDeduct ? "Chuyển tiền" : "Nhận tiền";
            case "WITHDRAWAL":
                return "Rút tiền";
            case "DEPOSIT":
            case "CASH_DEPOSIT":
                return "Nạp tiền";
            case "REVERSAL":
                return "Hoàn tiền";
            case "BILL_PAYMENT":
                return "Thanh toán hoá đơn";
            case "TOPUP":
                return "Nạp tiền điện thoại";
            case "OVERDRAFT_LIMIT":
                return "Cấp hạn mức thấu chi";
            case "LOAN_DISBURSEMENT":
                return "Giải ngân khoản vay";
            case "LOAN_REPAYMENT":
            case "LOAN_EARLY_SETTLEMENT":
                return "Thanh toán khoản vay";
            case "SWIFT_TRANSFER":
                return "Chuyển tiền quốc tế SWIFT";
            case "SWIFT_REFUND":
            case "SWIFT_COMPENSATION_REFUND":
                return "Hoàn tiền chuyển quốc tế";
            case "VAS_FLIGHT":
                return "Đặt vé máy bay";
            case "VAS_INSURANCE":
                return "Đóng BHXH / BHYT";
            case "VAS_TELCO":
                return "Nạp data / điện thoại";
            case "VAS_GAMECARD":
                return "Mua thẻ giải trí";
            case "VAS_REFUND":
                return "Hoàn tiền dịch vụ tiện ích";
            case "SAVINGS_DEPOSIT":
                return "Gửi tiết kiệm";
            case "SAVINGS_SETTLE":
                return "Tất toán tiết kiệm";
            case "SAVINGS_PARTIAL_WITHDRAW":
                return "Rút gốc tiết kiệm";
            case "CARD_PAYMENT":
            case "CARD_AUTHORIZED":
                return "Thanh toán thẻ";
            default:
                return "Giao dịch";
        }
    }

    private String payloadType(String type, boolean isDeduct) {
        if ("TRANSFER".equalsIgnoreCase(type)) {
            return isDeduct ? "TRANSFER_OUT" : "TRANSFER_IN";
        }
        if ("OVERDRAFT_LIMIT".equalsIgnoreCase(type)) {
            return "OVERDRAFT_LIMIT";
        }
        return type != null ? type.toUpperCase() : "TRANSACTION";
    }

    private BigDecimal displayAmount(TransactionEvent event, boolean isDeduct) {
        BigDecimal amount = event.getAmount() != null ? event.getAmount() : BigDecimal.ZERO;
        boolean reversal = "REVERSED".equalsIgnoreCase(event.getStatus());
        // Khi trừ tiền (hoặc hoàn tiền) thì tổng biến động bao gồm cả phí
        if ((isDeduct || reversal) && event.getFeeAmount() != null) {
            amount = amount.add(event.getFeeAmount());
        }
        return amount;
    }

    private BigDecimal snapshotBalance(TransactionEvent event, boolean isDeduct) {
        BigDecimal snapshot;
        if ("REVERSED".equalsIgnoreCase(event.getStatus())) {
            // Hoàn tiền ghi nhận số dư ví nguồn sau khi được hoàn
            snapshot = event.getSourceBalanceAfter();
        } else {
            snapshot = isDeduct ? event.getSourceBalanceAfter() : event.getTargetBalanceAfter();
        }
        return snapshot != null ? snapshot : BigDecimal.ZERO;
    }

    private String format(BigDecimal value) {
        return VI_NUMBER_FORMAT.get().format(value != null ? value : BigDecimal.ZERO);
    }

    private boolean hasText(String value) {
        return value != null && !value.isBlank();
    }

    private String nullSafe(String value) {
        return value != null ? value : "";
    }
}
