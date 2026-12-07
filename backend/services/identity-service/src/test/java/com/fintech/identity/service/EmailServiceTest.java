package com.fintech.identity.service;

import jakarta.mail.Address;
import jakarta.mail.Message;
import jakarta.mail.MessagingException;
import jakarta.mail.Provider;
import jakarta.mail.Session;
import jakarta.mail.Transport;
import jakarta.mail.URLName;
import jakarta.mail.internet.MimeMessage;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.Properties;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.*;

class EmailServiceTest {

    private EmailService emailService;

    @AfterEach
    void tearDown() {
        MockRecordingTransport.reset();
        if (emailService != null) {
            emailService.shutdown();
        }
    }

    @Test
    @DisplayName("sendOtpEmail: Bỏ qua khi email trống và không gọi JavaMailSender")
    void sendOtpEmail_BlankRecipient_Skips() throws Exception {
        JavaMailSender mailSender = mock(JavaMailSender.class);
        emailService = new EmailService(mailSender);

        CompletableFuture<Boolean> result = emailService.sendOtpEmail("   ", "123456", "REGISTER");

        assertThat(result.get()).isFalse();
        verifyNoInteractions(mailSender);
    }

    @Test
    @DisplayName("sendOtpEmail: Fast-fail khi chưa cấu hình SPRING_MAIL_PASSWORD")
    void sendOtpEmail_MissingPassword_FastFailsWithoutConnect() throws Exception {
        JavaMailSenderImpl impl = new JavaMailSenderImpl();
        impl.setHost("smtp.gmail.com");
        impl.setPort(587);
        impl.setUsername("sender@gmail.com");
        impl.setPassword("");

        emailService = new EmailService(impl);
        ReflectionTestUtils.setField(emailService, "senderEmail", "sender@gmail.com");

        CompletableFuture<Boolean> result = emailService.sendOtpEmail("user@gmail.com", "123456", "REGISTER");

        assertThat(result.get()).isFalse();
        assertThat(MockRecordingTransport.connectCount.get()).isZero();
    }

    @Test
    @DisplayName("sendOtpEmail: Fallback qua JavaMailSender.send khi không phải JavaMailSenderImpl")
    void sendOtpEmail_GenericMailSender_SendsSuccessfully() throws Exception {
        JavaMailSender mailSender = mock(JavaMailSender.class);
        Session session = Session.getInstance(new Properties());
        MimeMessage mime = new MimeMessage(session);
        when(mailSender.createMimeMessage()).thenReturn(mime);

        emailService = new EmailService(mailSender);
        ReflectionTestUtils.setField(emailService, "senderEmail", "sender@gmail.com");

        CompletableFuture<Boolean> result = emailService.sendOtpEmail("user@gmail.com", "654321", "FORGOT_PASSWORD");

        assertThat(result.get()).isTrue();
        verify(mailSender).send(mime);
        assertThat(mime.getSubject()).contains("khôi phục mật khẩu");
    }

    @Test
    @DisplayName("sendOtpEmail: Tái sử dụng kết nối SMTP ấm và tự retry 1 lần nếu kết nối cache bị ngắt")
    void sendOtpEmail_ReusesWarmTransportAndRetriesOnStaleSocket() throws Exception {
        MockRecordingTransport.reset();
        JavaMailSenderImpl impl = buildImplWithMockTransport();

        emailService = new EmailService(impl);
        ReflectionTestUtils.setField(emailService, "senderEmail", "sender@gmail.com");

        // Lần 1: mở kết nối mới và giữ lại trong pool
        assertThat(emailService.sendOtpEmail("u1@gmail.com", "111111", "REGISTER").get()).isTrue();
        assertThat(MockRecordingTransport.connectCount.get()).isEqualTo(1);
        assertThat(MockRecordingTransport.sendCount.get()).isEqualTo(1);
        assertThat(MockRecordingTransport.closeCount.get()).isZero();

        // Lần 2: tái sử dụng kết nối từ pool -> không tăng connectCount
        assertThat(emailService.sendOtpEmail("u2@gmail.com", "222222", "CHANGE_PIN").get()).isTrue();
        assertThat(MockRecordingTransport.connectCount.get()).isEqualTo(1);
        assertThat(MockRecordingTransport.sendCount.get()).isEqualTo(2);

        // Giả lập kết nối cache bị server đóng giữa chừng -> tự đóng kết nối cũ và retry 1 lần trên kết nối mới
        MockRecordingTransport.failNextSend.set(true);
        assertThat(emailService.sendOtpEmail("u3@gmail.com", "333333", "LOAN_APPLY").get()).isTrue();
        assertThat(MockRecordingTransport.connectCount.get()).isEqualTo(2);
        assertThat(MockRecordingTransport.sendCount.get()).isEqualTo(3);

        emailService.shutdown();
        assertThat(MockRecordingTransport.closeCount.get()).isEqualTo(2);
    }

    private JavaMailSenderImpl buildImplWithMockTransport() throws Exception {
        Session session = Session.getInstance(new Properties());
        session.setProvider(new Provider(
                Provider.Type.TRANSPORT,
                "smtp",
                MockRecordingTransport.class.getName(),
                "test",
                "1.0"
        ));
        JavaMailSenderImpl impl = new JavaMailSenderImpl();
        impl.setHost("smtp.gmail.com");
        impl.setPort(587);
        impl.setUsername("sender@gmail.com");
        impl.setPassword("app-password");
        impl.setSession(session);
        return impl;
    }

    public static class MockRecordingTransport extends Transport {
        static final AtomicInteger connectCount = new AtomicInteger();
        static final AtomicInteger sendCount = new AtomicInteger();
        static final AtomicInteger closeCount = new AtomicInteger();
        static final AtomicBoolean failNextSend = new AtomicBoolean();

        public MockRecordingTransport(Session session, URLName urlname) {
            super(session, urlname);
        }

        static void reset() {
            connectCount.set(0);
            sendCount.set(0);
            closeCount.set(0);
            failNextSend.set(false);
        }

        @Override
        protected boolean protocolConnect(String host, int port, String user, String password) {
            connectCount.incrementAndGet();
            return true;
        }

        @Override
        public void sendMessage(Message msg, Address[] addresses) throws MessagingException {
            if (failNextSend.compareAndSet(true, false)) {
                throw new MessagingException("Simulated stale SMTP socket");
            }
            sendCount.incrementAndGet();
        }

        @Override
        public synchronized void close() throws MessagingException {
            closeCount.incrementAndGet();
            super.close();
        }
    }
}
