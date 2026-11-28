package com.fintech.wallet.application.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.wallet.domain.exception.AccountClosureBlockedException;
import com.fintech.wallet.domain.exception.WalletNotFoundException;
import com.fintech.wallet.domain.model.Wallet;
import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.domain.port.out.WalletOutboxPort;
import com.fintech.wallet.domain.port.out.WalletPersistencePort;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.util.UUID;

@Service
public class WalletAccountClosureService {

    public static final String SUSPENSE_ACCOUNT = "SUSPENSE_ACCOUNT_CLOSURE";

    private final WalletPersistencePort walletPersistencePort;
    private final WalletOutboxPort walletOutboxPort;
    private final ObjectMapper objectMapper;

    public WalletAccountClosureService(WalletPersistencePort walletPersistencePort,
                                       WalletOutboxPort walletOutboxPort,
                                       ObjectMapper objectMapper) {
        this.walletPersistencePort = walletPersistencePort;
        this.walletOutboxPort = walletOutboxPort;
        this.objectMapper = objectMapper;
    }

    @Transactional
    public ClosureResult close(String walletId) {
        Wallet wallet = walletPersistencePort.findWalletByIdForUpdate(walletId)
                .orElseThrow(() -> new WalletNotFoundException("Không tìm thấy ví: " + walletId));

        if (wallet.getStatus() != null && wallet.getStatus().name().equals("BLOCKED")) {
            throw new AccountClosureBlockedException(
                    "Không thể xoá tài khoản đang bị khóa do nghi vấn AML. Vui lòng hoàn tất điều tra trước.");
        }

        BigDecimal amount = wallet.getBalance().getAmount();
        BigDecimal reserved = wallet.getReservedBalance() != null
                ? wallet.getReservedBalance()
                : BigDecimal.ZERO;
        if (reserved.signum() > 0) {
            throw new AccountClosureBlockedException(
                    "Không thể xoá tài khoản khi đang có giao dịch giữ chỗ. Vui lòng chờ giao dịch hoàn tất.");
        }
        if (amount.signum() < 0) {
            throw new AccountClosureBlockedException(
                    "Không thể xoá tài khoản còn dư nợ thấu chi. Vui lòng tất toán dư nợ trước.");
        }

        String transactionId = null;
        if (amount.signum() > 0) {
            transactionId = UUID.nameUUIDFromBytes(
                    ("ACCOUNT_CLOSURE:" + walletId).getBytes(StandardCharsets.UTF_8)).toString();
            WalletBalanceChangedPayload payload = new WalletBalanceChangedPayload(
                    walletId,
                    amount,
                    amount.negate(),
                    BigDecimal.ZERO,
                    wallet.getBalance().getCurrency(),
                    transactionId,
                    WalletBalanceChangedPayload.ChangeType.ACCOUNT_CLOSURE.name());
            try {
                WalletOutboxEvent event = WalletOutboxEvent.pending(
                        "WALLET", walletId, "ACCOUNT_CLOSURE", objectMapper.writeValueAsString(payload));
                walletOutboxPort.append(event);
            } catch (JsonProcessingException e) {
                throw new IllegalStateException("Không thể tạo sự kiện hạch toán đóng tài khoản", e);
            }
        }

        walletPersistencePort.deleteWalletById(walletId);
        return new ClosureResult(walletId, wallet.getOwnerId(), amount, wallet.getBalance().getCurrency(), transactionId);
    }

    public record ClosureResult(String walletId, String ownerId, BigDecimal sweptToSuspenseAmount,
                                 String currency, String ledgerTransactionId) {
    }
}
