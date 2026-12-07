package com.fintech.identity.service;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.dto.*;
import com.fintech.identity.repository.UserRepository;
import com.fintech.identity.repository.UserSessionRepository;
import com.fintech.identity.security.JwtTokenProvider;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.Duration;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class OtpServiceTest {

    @Mock
    private StringRedisTemplate redisTemplate;

    @Mock
    private ValueOperations<String, String> valueOperations;

    @Mock
    private UserRepository userRepository;

    @Mock
    private UserSessionRepository userSessionRepository;

    @Mock
    private PasswordEncoder passwordEncoder;

    @Mock
    private JwtTokenProvider tokenProvider;

    @Mock
    private EmailService emailService;

    private OtpService otpService;

    @BeforeEach
    void setUp() {
        lenient().when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        otpService = new OtpService(redisTemplate, userRepository, userSessionRepository, passwordEncoder, tokenProvider, emailService);
    }

    @Test
    @DisplayName("sendOtp: Sinh mã 6 số ngẫu nhiên và lưu Redis với TTL 180s thành công (FORGOT_PASSWORD)")
    void sendOtp_Success() throws Exception {
        String phone = "0987654321";
        String purpose = "FORGOT_PASSWORD";

        UserEntity user = UserEntity.builder()
                .id(UUID.randomUUID().toString())
                .phoneNumber(phone)
                .email("customer@gmail.com")
                .build();
        when(userRepository.existsByPhoneNumber(phone)).thenReturn(true);
        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.of(user));
        lenient().when(redisTemplate.hasKey(anyString())).thenReturn(false);

        OtpSendResponse response = otpService.sendOtp(phone, purpose);

        assertThat(response).isNotNull();
        assertThat(response.getPhoneNumber()).isEqualTo(phone);
        assertThat(response.getExpiresInSeconds()).isEqualTo(180);
        assertThat(response.getReferenceId()).isNotBlank();

        verify(valueOperations).set(eq("identity:otp:" + phone + ":" + purpose), anyString(), eq(Duration.ofSeconds(180)));
    }

    @Test
    @DisplayName("sendOtp: FORGOT_PASSWORD bị chặn khi SĐT không tồn tại trong hệ thống")
    void sendOtp_ForgotPassword_UserNotFound() {
        String phone = "0999999999";
        when(userRepository.existsByPhoneNumber(phone)).thenReturn(false);

        assertThatThrownBy(() -> otpService.sendOtp(phone, "FORGOT_PASSWORD"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("không tồn tại trong hệ thống");
    }

    @Test
    @DisplayName("verifyOtp: Xác thực đúng mã OTP, xóa cache và trả về otpToken hợp lệ")
    void verifyOtp_Success() {
        String phone = "0987654321";
        String purpose = "FORGOT_PASSWORD";
        String code = "123456";

        when(valueOperations.get("identity:otp:" + phone + ":" + purpose)).thenReturn("123456");
        when(tokenProvider.generateOtpToken(phone, purpose)).thenReturn("valid-jwt-otp-token");

        OtpVerifyResponse response = otpService.verifyOtp(phone, code, purpose);

        assertThat(response).isNotNull();
        assertThat(response.isVerified()).isTrue();
        assertThat(response.getOtpToken()).isEqualTo("valid-jwt-otp-token");

        verify(redisTemplate).delete("identity:otp:" + phone + ":" + purpose);
    }

    @Test
    @DisplayName("verifyOtp: Nhập sai mã OTP bị tăng số lần thử và báo lỗi")
    void verifyOtp_WrongCode() {
        String phone = "0987654321";
        String purpose = "FORGOT_PASSWORD";

        when(valueOperations.get("identity:otp:" + phone + ":" + purpose)).thenReturn("123456");
        when(valueOperations.increment("identity:otp:attempts:" + phone + ":" + purpose)).thenReturn(1L);

        assertThatThrownBy(() -> otpService.verifyOtp(phone, "999999", purpose))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Mã OTP không chính xác");

        verify(redisTemplate, never()).delete("identity:otp:" + phone + ":" + purpose);
    }

    @Test
    @DisplayName("verifyOtp: Nhập sai 3 lần thì khóa và yêu cầu mã mới")
    void verifyOtp_LockedAfter3FailedAttempts() {
        String phone = "0987654321";
        String purpose = "FORGOT_PASSWORD";
        String code = "123456";

        when(valueOperations.get("identity:otp:" + phone + ":" + purpose)).thenReturn(code);
        // Đã có 3 lần sai lưu trong Redis
        when(valueOperations.get("identity:otp:attempts:" + phone + ":" + purpose)).thenReturn("3");

        assertThatThrownBy(() -> otpService.verifyOtp(phone, "000000", purpose))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("quá 3 lần");

        verify(redisTemplate).delete("identity:otp:" + phone + ":" + purpose);
        verify(redisTemplate).delete("identity:otp:attempts:" + phone + ":" + purpose);
    }

    @Test
    @DisplayName("verifyOtp: Hết hạn OTP báo lỗi rõ ràng")
    void verifyOtp_Expired() {
        String phone = "0987654321";
        String purpose = "FORGOT_PASSWORD";

        when(valueOperations.get("identity:otp:" + phone + ":" + purpose)).thenReturn(null);

        assertThatThrownBy(() -> otpService.verifyOtp(phone, "123456", purpose))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Mã OTP đã hết hạn hoặc không tồn tại");
    }

    @Test
    @DisplayName("forgotPassword: Người dùng tồn tại sẽ kích hoạt gửi OTP")
    void forgotPassword_Success() throws Exception {
        String phone = "0987654321";
        UserEntity user = UserEntity.builder()
                .id(UUID.randomUUID().toString())
                .phoneNumber(phone)
                .email("customer@gmail.com")
                .build();

        when(userRepository.existsByPhoneNumber(phone)).thenReturn(true);
        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.of(user));

        OtpSendResponse response = otpService.forgotPassword(phone);

        assertThat(response).isNotNull();
        verify(valueOperations).set(eq("identity:otp:" + phone + ":FORGOT_PASSWORD"), anyString(), eq(Duration.ofSeconds(180)));
    }

    @Test
    @DisplayName("forgotPassword: SĐT không tồn tại báo lỗi bảo mật")
    void forgotPassword_UserNotFound() {
        String phone = "0999999999";
        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> otpService.forgotPassword(phone))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Số điện thoại không tồn tại");
    }

    @Test
    @DisplayName("forgotPassword: Tài khoản chưa liên kết email không thể gửi OTP khôi phục")
    void forgotPassword_NoEmail() {
        String phone = "0987654321";
        UserEntity user = UserEntity.builder()
                .id(UUID.randomUUID().toString())
                .phoneNumber(phone)
                .build(); // không có email

        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.of(user));

        assertThatThrownBy(() -> otpService.forgotPassword(phone))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("chưa liên kết email");
    }

    @Test
    @DisplayName("resetPassword: Cập nhật mật khẩu mới bằng otpToken và thu hồi session cũ")
    void resetPassword_Success() {
        String phone = "0987654321";
        String token = "valid-otp-token";
        String newPassword = "NewSecurePassword@123";

        UserEntity user = UserEntity.builder()
                .id("user-uuid-123")
                .phoneNumber(phone)
                .passwordHash("old-hash")
                .build();

        when(tokenProvider.validateOtpToken(token, phone, "FORGOT_PASSWORD")).thenReturn(true);
        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.of(user));
        when(passwordEncoder.encode(newPassword)).thenReturn("encoded-new-hash");

        otpService.resetPassword(phone, token, newPassword);

        assertThat(user.getPasswordHash()).isEqualTo("encoded-new-hash");
        verify(userRepository).save(user);
        verify(userSessionRepository).deleteByUserId("user-uuid-123");
    }

    @Test
    @DisplayName("sendOtp: Đăng ký tài khoản mới (REGISTER) gửi OTP thành công")
    void sendOtp_Register_Success() throws Exception {
        String phone = "0912345678";
        String email = "newuser@gmail.com";

        when(userRepository.existsByPhoneNumber(phone)).thenReturn(false);
        when(userRepository.existsByEmail(email)).thenReturn(false);

        OtpSendResponse response = otpService.sendOtp(phone, "REGISTER", email);

        assertThat(response).isNotNull();
        assertThat(response.getPhoneNumber()).isEqualTo(phone);
        verify(emailService).sendOtpEmail(eq(email), anyString(), eq("REGISTER"));
    }

    @Test
    @DisplayName("sendOtp: Cấp lại/Đổi mã PIN (RESET_PIN / CHANGE_PIN) gửi OTP thành công")
    void sendOtp_ResetPin_Success() throws Exception {
        String phone = "0987654321";
        UserEntity user = UserEntity.builder()
                .id("u-1")
                .phoneNumber(phone)
                .email("user@gmail.com")
                .build();
        when(userRepository.findByPhoneNumber(phone)).thenReturn(Optional.of(user));

        OtpSendResponse response = otpService.sendOtp(phone, "RESET_PIN");

        assertThat(response).isNotNull();
        verify(emailService).sendOtpEmail(eq("user@gmail.com"), anyString(), eq("RESET_PIN"));
    }

    @Test
    @DisplayName("sendOtp: Mục đích OTP không thuộc 3 nhóm nghiệp vụ được phép sẽ bị từ chối")
    void sendOtp_InvalidPurpose_ThrowsException() {
        assertThatThrownBy(() -> otpService.sendOtp("0987654321", "INVALID_PURPOSE"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("không được hỗ trợ");
    }

    @Test
    @DisplayName("sendOtp: Nếu gửi email bất đồng bộ thất bại thì xóa cooldown để người dùng gửi lại ngay")
    void sendOtp_AsyncEmailFailure_ClearsCooldown() {
        String phone = "0912345679";
        String email = "retry@gmail.com";

        when(userRepository.existsByPhoneNumber(phone)).thenReturn(false);
        when(userRepository.existsByEmail(email)).thenReturn(false);
        when(emailService.sendOtpEmail(eq(email), anyString(), eq("REGISTER")))
                .thenReturn(CompletableFuture.completedFuture(false));

        OtpSendResponse response = otpService.sendOtp(phone, "REGISTER", email);

        assertThat(response).isNotNull();
        verify(redisTemplate).delete("identity:otp:cooldown:" + phone + ":REGISTER");
    }
}

