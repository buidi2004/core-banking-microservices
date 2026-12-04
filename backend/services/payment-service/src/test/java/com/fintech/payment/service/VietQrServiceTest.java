package com.fintech.payment.service;

import com.fintech.payment.domain.entity.Bank;
import com.fintech.payment.dto.*;
import com.fintech.payment.repository.BankRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class VietQrServiceTest {

    @Mock
    private BankRepository bankRepository;

    private VietQrService vietQrService;

    @BeforeEach
    void setUp() {
        vietQrService = new VietQrService(bankRepository);
    }

    @Test
    @DisplayName("generateVietQr: Sinh chuỗi EMVCo hợp lệ có Tag 00..63 và mã QR Base64 PNG")
    void generateVietQr_Success() {
        VietQrGenerateRequest request = VietQrGenerateRequest.builder()
                .bankBin("970422") // MB Bank
                .accountNumber("0987654321")
                .amount(new BigDecimal("250000"))
                .purpose("Chuyen tien an trua")
                .build();

        VietQrResponse response = vietQrService.generateVietQr(request);

        assertThat(response).isNotNull();
        assertThat(response.getQrRaw()).startsWith("000201");
        assertThat(response.getQrRaw()).contains("A000000727"); // NAPAS GUID
        assertThat(response.getQrRaw()).contains("970422");     // Bank BIN
        assertThat(response.getQrRaw()).contains("0987654321"); // Account number
        assertThat(response.getQrRaw()).contains("6304");       // CRC tag
        assertThat(response.getQrDataUrl()).startsWith("data:image/png;base64,");
        assertThat(response.getBankBin()).isEqualTo("970422");
        assertThat(response.getAccountNumber()).isEqualTo("0987654321");
        assertThat(response.getAmount()).isEqualByComparingTo("250000");
    }

    @Test
    @DisplayName("decodeVietQr: Giải mã chính xác chuỗi VietQR chuẩn EMVCo và tính toán CRC16 chuẩn")
    void decodeVietQr_Success() {
        // Sinh 1 mã VietQR hợp lệ trước
        VietQrGenerateRequest genReq = VietQrGenerateRequest.builder()
                .bankBin("970436") // Vietcombank
                .accountNumber("1234567890")
                .amount(new BigDecimal("500000"))
                .purpose("Thanh toan tien nha")
                .build();

        when(bankRepository.findByBin("970436")).thenReturn(Optional.of(
                Bank.builder().bin("970436").shortName("Vietcombank").name("Ngân hàng Ngoại Thương Việt Nam").build()
        ));

        VietQrResponse genResp = vietQrService.generateVietQr(genReq);

        // Decode lại mã vừa sinh
        VietQrDecodeResponse decodeResp = vietQrService.decodeVietQr(genResp.getQrRaw());

        assertThat(decodeResp).isNotNull();
        assertThat(decodeResp.getBankBin()).isEqualTo("970436");
        assertThat(decodeResp.getBankName()).isEqualTo("Vietcombank");
        assertThat(decodeResp.getAccountNumber()).isEqualTo("1234567890");
        assertThat(decodeResp.getAmount()).isEqualByComparingTo("500000");
        assertThat(decodeResp.getPurpose()).isEqualTo("Thanh toan tien nha");
    }

    @Test
    @DisplayName("decodeVietQr: Chuỗi QR bị sửa đổi hoặc sai CRC16 bị từ chối")
    void decodeVietQr_CorruptedCrcFails() {
        String invalidQr = "00020101021238540010A00000072701240006970422011009876543210208QRIBFTTA53037045802VN6304FFFF";

        assertThatThrownBy(() -> vietQrService.decodeVietQr(invalidQr))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Mã VietQR không hợp lệ hoặc sai checksum");
    }

    @Test
    @DisplayName("getUserQrCode: Bỏ qrDataUrl để Mobile lấy đúng qrRaw EMVCo, chuẩn hóa SĐT +84 và BIN SENBANK 970499")
    void getUserQrCode_ReturnsRawEmvWithoutDataUrl() {
        when(bankRepository.findByCode("SENBANK")).thenReturn(Optional.of(
                Bank.builder().code("SENBANK").bin("970499").shortName("Sen Hồng Bank").name("Sen Hồng Bank").build()
        ));
        when(bankRepository.findByBin("970499")).thenReturn(Optional.of(
                Bank.builder().code("SENBANK").bin("970499").shortName("Sen Hồng Bank").name("Sen Hồng Bank").build()
        ));

        VietQrResponse response = vietQrService.getUserQrCode("+84987654321");

        assertThat(response.getQrDataUrl()).isNull();
        assertThat(response.getQrRaw()).startsWith("000201010211");
        assertThat(response.getQrCodeString()).isEqualTo(response.getQrRaw());
        assertThat(response.getQrString()).isEqualTo(response.getQrRaw());
        assertThat(response.getQrCode()).isEqualTo(response.getQrRaw());
        assertThat(response.getBankBin()).isEqualTo("970499");
        assertThat(response.getAccountNumber()).isEqualTo("0987654321");

        VietQrDecodeResponse decoded = vietQrService.decodeVietQr(response.getQrRaw());
        assertThat(decoded.getBankBin()).isEqualTo("970499");
        assertThat(decoded.getBankName()).isEqualTo("Sen Hồng Bank");
        assertThat(decoded.getAccountNumber()).isEqualTo("0987654321");
    }

    @Test
    @DisplayName("generateVietQr: Chuẩn hóa bankBin SENBANK -> 970499, nội dung có dấu tiếng Việt và trả qrCodeString/qrString")
    void generateVietQr_WithSenbankCodeAndVietnamesePurpose_RoundTripsCleanly() {
        when(bankRepository.findByCode("SENBANK")).thenReturn(Optional.of(
                Bank.builder().code("SENBANK").bin("970499").shortName("Sen Hồng Bank").name("Sen Hồng Bank").build()
        ));
        when(bankRepository.findByBin("970499")).thenReturn(Optional.of(
                Bank.builder().code("SENBANK").bin("970499").shortName("Sen Hồng Bank").name("Sen Hồng Bank").build()
        ));

        VietQrGenerateRequest request = VietQrGenerateRequest.builder()
                .bankBin("SENBANK")
                .accountNumber("0987654322")
                .amount(new BigDecimal("150000"))
                .purpose("Trả tiền ăn trưa đồng đội")
                .build();

        VietQrResponse generated = vietQrService.generateVietQr(request);

        assertThat(generated.getBankBin()).isEqualTo("970499");
        assertThat(generated.getQrCodeString()).isEqualTo(generated.getQrRaw());
        assertThat(generated.getQrString()).isEqualTo(generated.getQrRaw());
        assertThat(generated.getQrDataUrl()).startsWith("data:image/png;base64,");

        VietQrDecodeResponse decoded = vietQrService.scanQrPayload(generated.getQrCodeString());
        assertThat(decoded.getBankBin()).isEqualTo("970499");
        assertThat(decoded.getAccountNumber()).isEqualTo("0987654322");
        assertThat(decoded.getAmount()).isEqualByComparingTo("150000");
        assertThat(decoded.getPurpose()).isEqualTo("Tra tien an trua dong doi");
    }

    @Test
    @DisplayName("decodeVietQr: Tài khoản chứa chuỗi '6304' vẫn kiểm tra đúng Tag 63 ở cuối chuỗi")
    void decodeVietQr_AccountContaining6304_DecodesSuccessfully() {
        VietQrGenerateRequest request = VietQrGenerateRequest.builder()
                .bankBin("970499")
                .accountNumber("0963041234")
                .amount(new BigDecimal("63040"))
                .purpose("Test 6304")
                .build();

        VietQrResponse generated = vietQrService.generateVietQr(request);
        VietQrDecodeResponse decoded = vietQrService.decodeVietQr(generated.getQrRaw());

        assertThat(decoded.getAccountNumber()).isEqualTo("0963041234");
        assertThat(decoded.getAmount()).isEqualByComparingTo("63040");
    }
}

