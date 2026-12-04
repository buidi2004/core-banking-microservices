package com.fintech.ledger.application.kafka;

import com.fintech.ledger.application.dto.TransactionEventMessage;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.util.Map;

/**
 * Chuyển 2 schema payload Kafka về TransactionEventMessage (hợp đồng nội bộ của LedgerService):
 *
 * 1) wallet balance-changed (Agent 2, key = walletId):
 *    { walletId, transactionId?, event/direction: CREDIT|DEBIT, amount, currency? , balanceAfter? }
 *    - CREDIT  (số dư tăng)  ≈ DEPOSIT  → Nợ BANK_SETTLEMENT, Có CUSTOMER_DEPOSITS:{walletId}
 *    - DEBIT   (số dư giảm) ≈ WITHDRAWAL → Nợ CUSTOMER_DEPOSITS:{walletId}, Có BANK_SETTLEMENT
 *
 * 2) payment transaction-lifecycle (Agent 3, key = transactionId):
 *    { transactionId, type/eventType, status/sagaStatus, sourceWalletId, targetWalletId, amount, currency }
 *    - PASS THÔNG trực tiếp vì cùng hợp đồng TransactionEvent (SUCCESS → POSTED, REVERSED → bù).
 */
@Component
public class KafkaLedgerEventTranslator {

    public TransactionEventMessage fromWalletBalanceChanged(KafkaEventEnvelope envelope) {
        Map<String, Object> payload = requirePayload(envelope);
        String walletId = requireString(payload, "walletId", "wallet_id", "WalletId");
        BigDecimal amount = requireAmount(payload);
        String direction = firstString(payload, "event", "direction", "changeType", "balanceChangeEvent", "type");
        String transactionId = firstString(payload, "transactionId", "TransactionId", "txId");
        String currency = firstString(payload, "currency", "Currency");
        if (currency == null) {
            currency = "VND";
        }

        if (!"ACCOUNT_CLOSURE".equalsIgnoreCase(direction) && isPaymentTransaction(transactionId)) {
            // Giao dịch thanh toán được điều phối bởi Payment Service (P2P Transfer, nạp/rút, hoá đơn, vay...).
            // Bút toán kép hoàn chỉnh (đầy đủ 2 bên Nợ/Có) sẽ được ghi sổ qua topic payment.transaction-lifecycle
            // hoặc RabbitMQ. Bỏ qua sự kiện biến động số dư đơn lẻ để tránh ghi đè và làm sai lệch Sổ cái.
            return null;
        }

        if (transactionId == null || transactionId.isBlank()) {
            transactionId = "wallet-event:" + walletId + ":" + envelope.getEventId();
        }

        TransactionEventMessage event = new TransactionEventMessage();
        event.setEventId(envelope.getEventId());
        event.setTransactionId(transactionId);
        if ("ACCOUNT_CLOSURE".equalsIgnoreCase(direction)) {
            event.setType("ACCOUNT_CLOSURE");
            event.setSourceWalletId(walletId);
        } else if ("CREDIT".equalsIgnoreCase(direction) || "DEPOSIT".equalsIgnoreCase(direction) || "TRANSFER_IN".equalsIgnoreCase(direction)) {
            event.setType("DEPOSIT");
            event.setTargetWalletId(walletId);
        } else if ("DEBIT".equalsIgnoreCase(direction) || "WITHDRAWAL".equalsIgnoreCase(direction) || "TRANSFER_OUT".equalsIgnoreCase(direction)) {
            event.setType("WITHDRAWAL");
            event.setSourceWalletId(walletId);
        } else if ("RESERVE".equalsIgnoreCase(direction) || "RELEASE".equalsIgnoreCase(direction)
                || "OVERDRAFT_LIMIT".equalsIgnoreCase(direction) || "LIMIT_UPDATE".equalsIgnoreCase(direction)) {
            return null;
        } else {
            throw new IllegalArgumentException("Wallet balance-changed event must carry CREDIT or DEBIT direction, got: "
                    + direction + ", envelope=" + envelope);
        }
        event.setStatus("SUCCESS");
        event.setAmount(amount);
        event.setCurrency(currency);
        event.setOccurredAt(envelope.timestampInstant());
        return event;
    }

    public TransactionEventMessage fromPaymentLifecycle(KafkaEventEnvelope envelope) {
        return fromPaymentLifecycle(envelope, null);
    }

    public TransactionEventMessage fromPaymentLifecycle(KafkaEventEnvelope envelope, String messageKey) {
        Map<String, Object> payload = requirePayload(envelope);
        String transactionId = firstString(payload, "transactionId", "transaction_id", "TransactionId", "depositCode");
        if ((transactionId == null || transactionId.isBlank()) && messageKey != null && !messageKey.isBlank()) {
            transactionId = messageKey;
        }
        if (transactionId == null || transactionId.isBlank()) {
            transactionId = requireString(payload, "transactionId", "transaction_id", "TransactionId");
        }
        BigDecimal amount = requireAmount(payload);
        String type = firstString(payload, "type", "transactionType", "eventType");
        if ("DepositCompletedEvent".equalsIgnoreCase(type)) {
            type = "CASH_DEPOSIT";
        }
        String status = firstString(payload, "status", "sagaStatus", "eventStatus", "lifecycleStatus");
        if ((status == null || status.isBlank()) && "CASH_DEPOSIT".equalsIgnoreCase(type)) {
            status = "COMPLETED";
        }

        TransactionEventMessage event = new TransactionEventMessage();
        event.setEventId(envelope.getEventId() != null ? envelope.getEventId() : "evt-" + transactionId);
        event.setTransactionId(transactionId);
        event.setType(type);
        event.setStatus(status);
        event.setSourceWalletId(firstString(payload, "sourceWalletId", "source_wallet_id", "sourceWallet"));
        event.setTargetWalletId(firstString(payload, "targetWalletId", "target_wallet_id", "targetWallet", "accountNumber"));
        event.setAmount(amount);
        String currency = firstString(payload, "currency", "Currency");
        event.setCurrency(currency != null ? currency : "VND");
        event.setOccurredAt(envelope.timestampInstant());
        return event;
    }

    public TransactionEventMessage fromCardAuthorized(KafkaEventEnvelope envelope, String messageKey) {
        Map<String, Object> payload = requirePayload(envelope);
        Object approvedObj = firstValue(payload, "approved");
        if (approvedObj != null && "false".equalsIgnoreCase(String.valueOf(approvedObj))) {
            return null;
        }
        String authId = firstString(payload, "authorizationId", "transactionId");
        if ((authId == null || authId.isBlank()) && messageKey != null && !messageKey.isBlank()) {
            authId = messageKey;
        }
        if (authId == null || authId.isBlank()) {
            throw new IllegalArgumentException("Card authorization event missing authorizationId");
        }
        Object rawAmount = firstValue(payload, "amountVnd", "amount");
        if (rawAmount == null) {
            throw new IllegalArgumentException("Card authorization event missing amountVnd");
        }
        BigDecimal parsed = new BigDecimal(String.valueOf(rawAmount)).abs();
        if (parsed.signum() <= 0) {
            throw new IllegalArgumentException("Card authorization amount must be positive, got: " + parsed);
        }

        String cardId = firstString(payload, "cardId");
        String reservationId = firstString(payload, "walletReservationId");
        String sourceAccount = (reservationId != null && !reservationId.isBlank())
                ? reservationId
                : "CARD-" + (cardId != null && !cardId.isBlank() ? cardId : authId);
        String currency = firstString(payload, "currency", "Currency");

        TransactionEventMessage event = new TransactionEventMessage();
        event.setEventId(envelope.getEventId() != null ? envelope.getEventId() : "evt-card-" + authId);
        event.setTransactionId(authId);
        event.setType("CARD_PAYMENT");
        event.setStatus("COMPLETED");
        event.setSourceWalletId(sourceAccount);
        event.setAmount(parsed);
        event.setCurrency(currency != null ? currency : "VND");
        event.setOccurredAt(envelope.timestampInstant());
        return event;
    }

    private Map<String, Object> requirePayload(KafkaEventEnvelope envelope) {
        if (envelope == null) {
            throw new IllegalArgumentException("Kafka envelope is null");
        }
        Map<String, Object> payload = envelope.getPayload();
        if (payload == null) {
            throw new IllegalArgumentException("Kafka envelope must carry payload: " + envelope);
        }
        if (envelope.getEventId() == null || envelope.getEventId().isBlank()) {
            String derived = firstString(payload, "depositCode", "deposit_code", "transactionId", "txId");
            if (derived != null && !derived.isBlank()) {
                envelope.setEventId("evt-" + derived);
            } else {
                throw new IllegalArgumentException("Kafka envelope must carry eventId (idempotency key)");
            }
        }
        return payload;
    }

    private String requireString(Map<String, Object> payload, String... keys) {
        String value = firstString(payload, keys);
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException("Payload must carry one of keys " + String.join("/", keys));
        }
        return value;
    }

    private BigDecimal requireAmount(Map<String, Object> payload) {
        Object amount = firstValue(payload, "amount", "Amount", "value", "changeAmount", "ChangeAmount");
        if (amount == null) {
            throw new IllegalArgumentException("Payload must carry amount");
        }
        BigDecimal parsed = new BigDecimal(String.valueOf(amount)).abs();
        if (parsed.signum() <= 0) {
            throw new IllegalArgumentException("Amount must be strictly positive, got: " + parsed);
        }
        return parsed;
    }

    private String firstString(Map<String, Object> payload, String... keys) {
        Object value = firstValue(payload, keys);
        return value != null ? String.valueOf(value) : null;
    }

    private Object firstValue(Map<String, Object> payload, String... keys) {
        for (String key : keys) {
            if (payload.containsKey(key) && payload.get(key) != null) {
                return payload.get(key);
            }
        }
        return null;
    }

    public static boolean isPaymentTransaction(String txId) {
        if (txId == null || txId.isBlank()) {
            return false;
        }
        // UUID v4 format (36 chars: 8-4-4-4-12)
        if (txId.length() == 36 && txId.charAt(8) == '-' && txId.charAt(13) == '-' && txId.charAt(18) == '-' && txId.charAt(23) == '-') {
            return true;
        }
        String upper = txId.toUpperCase();
        return upper.startsWith("TXN_") || upper.startsWith("DEP_") || upper.startsWith("DEP-")
                || upper.startsWith("WDR_") || upper.startsWith("SAV_") || upper.startsWith("LN_")
                || upper.startsWith("BILL_") || upper.startsWith("LOTTERY_");
    }
}
