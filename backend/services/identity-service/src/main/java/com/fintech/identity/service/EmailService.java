package com.fintech.identity.service;

import com.fintech.identity.config.AsyncMailConfig;
import jakarta.annotation.PreDestroy;
import jakarta.mail.Address;
import jakarta.mail.MessagingException;
import jakarta.mail.Session;
import jakarta.mail.Transport;
import jakarta.mail.internet.MimeMessage;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.util.Date;
import java.util.Deque;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ConcurrentLinkedDeque;

@Slf4j
@Service
@RequiredArgsConstructor
public class EmailService {

    private static final int MAX_POOLED_TRANSPORTS = 2;
    private static final long TRANSPORT_MAX_IDLE_MS = 90_000L;
    private static final long TRANSPORT_MAX_LIFETIME_MS = 240_000L;
    private static final long TRANSPORT_PING_THRESHOLD_MS = 15_000L;

    private static final String OTP_HTML_TEMPLATE = """
            <!DOCTYPE html>
            <html lang="vi">
            <head>
              <meta charset="UTF-8">
              <meta name="viewport" content="width=device-width, initial-scale=1.0">
              <title>Mã xác thực OTP - Sen Hồng Bank</title>
              <style>
                body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #f4f6f9; margin: 0; padding: 20px; color: #333; }
                .container { max-width: 560px; margin: 0 auto; background: #ffffff; border-radius: 16px; overflow: hidden; box-shadow: 0 4px 20px rgba(0,0,0,0.08); }
                .header { background: linear-gradient(135deg, #0088cc 0%, #005580 100%); padding: 32px 24px; text-align: center; color: #ffffff; }
                .header h1 { margin: 0; font-size: 24px; font-weight: 700; letter-spacing: 0.5px; }
                .header p { margin: 6px 0 0 0; font-size: 13px; opacity: 0.9; }
                .content { padding: 32px 28px; }
                .purpose-badge { display: inline-block; background: #e6f4fa; color: #0077aa; padding: 6px 14px; border-radius: 20px; font-size: 13px; font-weight: 600; margin-bottom: 20px; }
                .otp-box { background: #f8fafc; border: 2px dashed #0088cc; border-radius: 12px; padding: 20px; text-align: center; margin: 24px 0; }
                .otp-label { font-size: 12px; text-transform: uppercase; color: #64748b; letter-spacing: 1px; font-weight: 600; }
                .otp-code { font-size: 38px; font-weight: 800; color: #0088cc; letter-spacing: 10px; margin: 8px 0; font-family: monospace; }
                .otp-expiry { font-size: 12px; color: #ef4444; font-weight: 600; }
                .notice { background: #fffbeb; border-left: 4px solid #f59e0b; padding: 12px 16px; border-radius: 6px; font-size: 13px; color: #92400e; line-height: 1.5; margin-top: 24px; }
                .footer { background: #f8fafc; padding: 20px; text-align: center; font-size: 12px; color: #94a3b8; border-top: 1px solid #e2e8f0; }
              </style>
            </head>
            <body>
              <div class="container">
                <div class="header">
                  <h1>SEN HỒNG BANK</h1>
                  <p>Hệ Thống Ngân Hàng Số & Ví Điện Tử Core Banking</p>
                </div>
                <div class="content">
                  <div class="purpose-badge">{{PURPOSE_DESC}}</div>
                  <p>Kính chào Quý khách,</p>
                  <p>Quý khách vừa thực hiện yêu cầu xác thực trên hệ thống <strong>Sen Hồng Bank</strong>. Dưới đây là mã xác thực OTP dùng một lần của Quý khách:</p>
                  
                  <div class="otp-box">
                    <div class="otp-label">MÃ XÁC THỰC OTP (ONE-TIME PASSWORD)</div>
                    <div class="otp-code">{{OTP_CODE}}</div>
                    <div class="otp-expiry">⏳ Mã có hiệu lực trong 3 phút (180 giây)</div>
                  </div>

                  <div class="notice">
                    <strong>⚠️ CẢNH BÁO BẢO MẬT:</strong><br>
                    Nhân viên Sen Hồng Bank <strong>KHÔNG BAO GIỜ</strong> yêu cầu Quý khách cung cấp mã OTP, mật khẩu hay mã PIN dưới bất kỳ hình thức nào. Tuyệt đối không chia sẻ mã này cho người khác.
                  </div>
                </div>
                <div class="footer">
                  <p>Tổng đài CSKH 24/7: <strong>1900 6868</strong> | Email hỗ trợ: support@senhongbank.com.vn</p>
                  <p>© 2026 Sen Hồng Bank - Core Banking Microservices. All rights reserved.</p>
                </div>
              </div>
            </body>
            </html>
            """;

    private final JavaMailSender mailSender;
    private final Deque<PooledTransport> transportPool = new ConcurrentLinkedDeque<>();
    private volatile boolean shuttingDown = false;

    @Value("${spring.mail.username:buidi7170@gmail.com}")
    private String senderEmail;

    private record PooledTransport(Transport transport, long createdAtMs, long lastUsedAtMs) {
    }

    /**
     * Gửi email OTP bất đồng bộ trên executor riêng và tái sử dụng kết nối SMTP ấm
     * để không chặn luồng HTTP và giảm độ trễ bắt tay TLS/AUTH với Gmail.
     */
    @Async(AsyncMailConfig.OTP_MAIL_EXECUTOR)
    public CompletableFuture<Boolean> sendOtpEmail(String recipientEmail, String otpCode, String purpose) {
        if (recipientEmail == null || recipientEmail.isBlank()) {
            log.warn("[EmailService] Bỏ qua gửi email do địa chỉ email trống");
            return CompletableFuture.completedFuture(false);
        }

        if (mailSender instanceof JavaMailSenderImpl impl
                && (impl.getPassword() == null || impl.getPassword().isBlank())) {
            log.warn("[EmailService] Chưa cấu hình SPRING_MAIL_PASSWORD — bỏ qua kết nối SMTP tới {}", recipientEmail);
            return CompletableFuture.completedFuture(false);
        }

        long startNs = System.nanoTime();
        try {
            log.info("[EmailService] Đang gửi mã OTP={} tới email={} (purpose={})...", otpCode, recipientEmail, purpose);

            MimeMessage mimeMessage = mailSender.createMimeMessage();
            MimeMessageHelper helper = new MimeMessageHelper(
                    mimeMessage,
                    false,
                    StandardCharsets.UTF_8.name()
            );

            String effectiveFrom = (senderEmail != null && !senderEmail.isBlank())
                    ? senderEmail
                    : "buidi7170@gmail.com";
            helper.setFrom(effectiveFrom, "Sen Hồng Bank");
            helper.setTo(recipientEmail);
            helper.setSubject(resolveSubject(purpose));
            helper.setText(buildOtpHtml(otpCode, purpose), true);

            boolean reusedConnection = sendMimeMessage(mimeMessage);
            long elapsedMs = (System.nanoTime() - startNs) / 1_000_000L;
            log.info("[EmailService] Gửi email OTP tới {} thành công (purpose={}, took={}ms, pooled={})!",
                    recipientEmail, purpose, elapsedMs, reusedConnection);
            return CompletableFuture.completedFuture(true);
        } catch (Exception e) {
            long elapsedMs = (System.nanoTime() - startNs) / 1_000_000L;
            log.error("[EmailService] Lỗi khi gửi email OTP tới {} sau {}ms: {}",
                    recipientEmail, elapsedMs, e.getMessage(), e);
            return CompletableFuture.completedFuture(false);
        }
    }

    private boolean sendMimeMessage(MimeMessage mimeMessage) throws MessagingException {
        if (!(mailSender instanceof JavaMailSenderImpl impl)) {
            mailSender.send(mimeMessage);
            return false;
        }

        if (mimeMessage.getSentDate() == null) {
            mimeMessage.setSentDate(new Date());
        }
        mimeMessage.saveChanges();
        Address[] recipients = mimeMessage.getAllRecipients();

        PooledTransport pooled = borrowTransport();
        if (pooled != null) {
            try {
                pooled.transport().sendMessage(mimeMessage, recipients);
                returnTransport(pooled.createdAtMs(), pooled.transport());
                return true;
            } catch (MessagingException ex) {
                closeQuietly(pooled.transport());
                log.debug("[EmailService] Kết nối SMTP cache không còn hợp lệ, mở kết nối mới: {}", ex.getMessage());
            }
        }

        Transport fresh = createConnectedTransport(impl);
        long now = System.currentTimeMillis();
        try {
            fresh.sendMessage(mimeMessage, recipients);
            returnTransport(now, fresh);
            return false;
        } catch (MessagingException ex) {
            closeQuietly(fresh);
            throw ex;
        }
    }

    private PooledTransport borrowTransport() {
        long now = System.currentTimeMillis();
        PooledTransport candidate;
        while ((candidate = transportPool.pollFirst()) != null) {
            long age = now - candidate.createdAtMs();
            long idle = now - candidate.lastUsedAtMs();
            if (age > TRANSPORT_MAX_LIFETIME_MS || idle > TRANSPORT_MAX_IDLE_MS) {
                closeQuietly(candidate.transport());
                continue;
            }
            if (idle > TRANSPORT_PING_THRESHOLD_MS && !isTransportAlive(candidate.transport())) {
                closeQuietly(candidate.transport());
                continue;
            }
            return candidate;
        }
        return null;
    }

    private boolean isTransportAlive(Transport transport) {
        try {
            return transport.isConnected();
        } catch (Exception e) {
            return false;
        }
    }

    private Transport createConnectedTransport(JavaMailSenderImpl impl) throws MessagingException {
        Session session = impl.getSession();
        String protocol = (impl.getProtocol() != null && !impl.getProtocol().isBlank())
                ? impl.getProtocol()
                : JavaMailSenderImpl.DEFAULT_PROTOCOL;
        Transport transport = session.getTransport(protocol);
        transport.connect(impl.getHost(), impl.getPort(), impl.getUsername(), impl.getPassword());
        return transport;
    }

    private void returnTransport(long createdAtMs, Transport transport) {
        if (shuttingDown || transport == null) {
            closeQuietly(transport);
            return;
        }
        if (transportPool.size() >= MAX_POOLED_TRANSPORTS) {
            closeQuietly(transport);
            return;
        }
        transportPool.offerFirst(new PooledTransport(transport, createdAtMs, System.currentTimeMillis()));
        while (transportPool.size() > MAX_POOLED_TRANSPORTS) {
            PooledTransport evicted = transportPool.pollLast();
            if (evicted != null) {
                closeQuietly(evicted.transport());
            }
        }
    }

    private void closeQuietly(Transport transport) {
        if (transport == null) {
            return;
        }
        try {
            transport.close();
        } catch (Exception ignored) {
        }
    }

    @PreDestroy
    public void shutdown() {
        shuttingDown = true;
        PooledTransport entry;
        while ((entry = transportPool.pollFirst()) != null) {
            closeQuietly(entry.transport());
        }
    }

    private String resolveSubject(String purpose) {
        return switch (purpose != null ? purpose.toUpperCase() : "") {
            case "REGISTER" -> "[Sen Hồng Bank] Mã xác thực OTP đăng ký tài khoản mới";
            case "FORGOT_PASSWORD", "RESET_PASSWORD" -> "[Sen Hồng Bank] Mã xác thực OTP khôi phục mật khẩu";
            case "CHANGE_PASSWORD" -> "[Sen Hồng Bank] Mã xác thực OTP đổi mật khẩu tài khoản";
            case "RESET_PIN", "CHANGE_PIN" -> "[Sen Hồng Bank] Mã xác thực OTP đổi/cấp lại mã PIN giao dịch";
            case "LOAN", "LOAN_APPLY" -> "[Sen Hồng Bank] Mã xác thực OTP đề nghị vay tiêu dùng";
            default -> "[Sen Hồng Bank] Mã xác thực OTP của Quý khách";
        };
    }

    private String buildOtpHtml(String otpCode, String purpose) {
        String purposeDescription = switch (purpose != null ? purpose.toUpperCase() : "") {
            case "REGISTER" -> "Đăng ký mở tài khoản ví Sen Hồng Bank";
            case "FORGOT_PASSWORD", "RESET_PASSWORD" -> "Khôi phục mật khẩu tài khoản ví";
            case "CHANGE_PASSWORD" -> "Đổi mật khẩu tài khoản ví";
            case "RESET_PIN", "CHANGE_PIN" -> "Đổi / Cấp lại mã PIN giao dịch";
            case "LOAN", "LOAN_APPLY" -> "Xác nhận đề nghị vay tiêu dùng tín chấp";
            default -> "Xác minh bảo mật tài khoản";
        };

        return OTP_HTML_TEMPLATE
                .replace("{{PURPOSE_DESC}}", purposeDescription)
                .replace("{{OTP_CODE}}", otpCode);
    }
}
