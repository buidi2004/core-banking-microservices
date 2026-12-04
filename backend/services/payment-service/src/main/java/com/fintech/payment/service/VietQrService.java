package com.fintech.payment.service;

import com.fintech.payment.domain.entity.Bank;
import com.fintech.payment.dto.*;
import com.fintech.payment.repository.BankRepository;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.EncodeHintType;
import com.google.zxing.client.j2se.MatrixToImageWriter;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.text.Normalizer;
import java.util.Base64;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

@Slf4j
@Service
@RequiredArgsConstructor
public class VietQrService {

    private static final String DEFAULT_SENBANK_BIN = "970499";
    private static final Pattern PHONE_PATTERN = Pattern.compile("^(?:\\+?84|0)(?:3|5|7|8|9)\\d{8}$");
    private static final Pattern UUID_PATTERN = Pattern.compile("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$");

    private final BankRepository bankRepository;

    public VietQrResponse generateVietQr(VietQrGenerateRequest request) {
        String resolvedBin = resolveBankBin(request.getBankBin());
        String normalizedAccount = normalizeBeneficiaryAccount(request.getAccountNumber(), resolvedBin);
        VietQrGenerateRequest normalizedReq = VietQrGenerateRequest.builder()
                .bankBin(resolvedBin)
                .accountNumber(normalizedAccount)
                .amount(request.getAmount())
                .purpose(request.getPurpose())
                .build();

        String rawQr = buildEmvCoString(normalizedReq);
        String dataUrl = renderQrImageBase64(rawQr, 320, 320);

        return VietQrResponse.builder()
                .qrRaw(rawQr)
                .qrCodeString(rawQr)
                .qrString(rawQr)
                .qrCode(rawQr)
                .qrDataUrl(dataUrl)
                .bankBin(resolvedBin)
                .accountNumber(normalizedAccount)
                .amount(request.getAmount())
                .purpose(request.getPurpose())
                .build();
    }

    public VietQrDecodeResponse scanQrPayload(String rawInput) {
        if (rawInput == null || rawInput.isBlank()) {
            throw new IllegalArgumentException("Chuỗi mã QR không được để trống.");
        }
        String trimmed = rawInput.trim();
        String compact = trimmed.replaceAll("[\\s.\\-]", "");
        if (PHONE_PATTERN.matcher(compact).matches() || UUID_PATTERN.matcher(trimmed).matches()) {
            String bin = resolveSenBankBin();
            String account = normalizeBeneficiaryAccount(trimmed, bin);
            return VietQrDecodeResponse.builder()
                    .bankBin(bin)
                    .bankName(resolveBankName(bin))
                    .accountNumber(account)
                    .purpose("")
                    .serviceCode("QRIBFTTA")
                    .build();
        }
        return decodeVietQr(trimmed);
    }

    public VietQrDecodeResponse decodeVietQr(String qrString) {
        if (qrString == null || qrString.isBlank()) {
            throw new IllegalArgumentException("Chuỗi VietQR không đúng định dạng chuẩn.");
        }
        String normalizedQr = qrString.trim();
        if (normalizedQr.length() < 16) {
            throw new IllegalArgumentException("Chuỗi VietQR không đúng định dạng chuẩn.");
        }

        // Verify trailing CRC16 Checksum (Tag 63 is always the last 8 chars: 6304 + 4 hex digits).
        int crcIndex = normalizedQr.length() - 8;
        if (crcIndex < 8 || !"6304".equals(normalizedQr.substring(crcIndex, crcIndex + 4))) {
            throw new IllegalArgumentException("Mã VietQR không hợp lệ hoặc thiếu trường mã kiểm tra CRC (Tag 63).");
        }

        String dataForCrc = normalizedQr.substring(0, crcIndex + 4);
        String expectedCrc = normalizedQr.substring(crcIndex + 4).toUpperCase(Locale.ROOT);
        String actualCrc = calculateCrc16(dataForCrc).toUpperCase(Locale.ROOT);

        if (!expectedCrc.equals(actualCrc)) {
            log.warn("VietQR CRC16 Mismatch: expected={}, actual={}", expectedCrc, actualCrc);
            throw new IllegalArgumentException("Mã VietQR không hợp lệ hoặc sai checksum.");
        }

        // Parse TLV Elements
        Map<String, String> tags = parseTlv(normalizedQr.substring(0, crcIndex));

        String merchantInfo = tags.get("38");
        if (merchantInfo == null) {
            throw new IllegalArgumentException("Không tìm thấy thông tin tài khoản thụ hưởng trong mã QR.");
        }

        Map<String, String> subTags = parseTlv(merchantInfo);
        String consumerAccountInfo = subTags.get("01");
        String bankBin = "";
        String accountNumber = "";

        if (consumerAccountInfo != null) {
            Map<String, String> accountTags = parseTlv(consumerAccountInfo);
            bankBin = resolveBankBin(accountTags.getOrDefault("00", ""));
            accountNumber = normalizeBeneficiaryAccount(accountTags.getOrDefault("01", ""), bankBin);
        }

        if (accountNumber.isBlank()) {
            throw new IllegalArgumentException("Không tìm thấy số tài khoản thụ hưởng trong mã VietQR.");
        }

        String amountStr = tags.get("54");
        BigDecimal amount = null;
        if (amountStr != null && !amountStr.isBlank()) {
            try {
                amount = new BigDecimal(amountStr.trim());
            } catch (NumberFormatException e) {
                throw new IllegalArgumentException("Số tiền trong mã VietQR không hợp lệ.");
            }
        }

        String purpose = "";
        String additionalData = tags.get("62");
        if (additionalData != null) {
            Map<String, String> addTags = parseTlv(additionalData);
            purpose = addTags.getOrDefault("08", "");
        }

        String bankName = resolveBankName(bankBin);

        return VietQrDecodeResponse.builder()
                .bankBin(bankBin)
                .bankName(bankName)
                .accountNumber(accountNumber)
                .amount(amount)
                .purpose(purpose)
                .serviceCode(subTags.getOrDefault("02", "QRIBFTTA"))
                .build();
    }

    public VietQrResponse getUserQrCode(String userId) {
        String bankBin = resolveSenBankBin();
        String accountNumber = normalizeBeneficiaryAccount(userId, bankBin);
        String defaultPurpose = "Chuyen tien SenBank";
        String rawQr = buildEmvCoString(VietQrGenerateRequest.builder()
                .bankBin(bankBin)
                .accountNumber(accountNumber)
                .purpose(defaultPurpose)
                .build());

        // Omit qrDataUrl on /users/me/qrcode so Mobile QrRemoteDataSource.getMyQr() reads qrRaw EMVCo string cleanly.
        return VietQrResponse.builder()
                .qrRaw(rawQr)
                .qrCodeString(rawQr)
                .qrString(rawQr)
                .qrCode(rawQr)
                .qrDataUrl(null)
                .bankBin(bankBin)
                .accountNumber(accountNumber)
                .purpose(defaultPurpose)
                .build();
    }

    private String buildEmvCoString(VietQrGenerateRequest request) {
        StringBuilder sb = new StringBuilder();
        boolean hasPositiveAmount = request.getAmount() != null && request.getAmount().compareTo(BigDecimal.ZERO) > 0;

        // Tag 00: Payload Format Indicator (01)
        appendTlv(sb, "00", "01");

        // Tag 01: Point of Initiation (11=Static, 12=Dynamic with amount)
        appendTlv(sb, "01", hasPositiveAmount ? "12" : "11");

        // Tag 38: Merchant Account Information
        StringBuilder merchant = new StringBuilder();
        appendTlv(merchant, "00", "A000000727"); // NAPAS AID/GUID

        StringBuilder beneficiary = new StringBuilder();
        appendTlv(beneficiary, "00", sanitizeEmvAscii(request.getBankBin(), 32));
        appendTlv(beneficiary, "01", sanitizeEmvAscii(request.getAccountNumber(), 60));

        appendTlv(merchant, "01", beneficiary.toString());
        appendTlv(merchant, "02", "QRIBFTTA"); // Fast transfer service code

        appendTlv(sb, "38", merchant.toString());

        // Tag 53: Transaction Currency (704 = VND)
        appendTlv(sb, "53", "704");

        // Tag 54: Amount (if provided)
        if (hasPositiveAmount) {
            appendTlv(sb, "54", request.getAmount().toBigInteger().toString());
        }

        // Tag 58: Country Code (VN)
        appendTlv(sb, "58", "VN");

        // Tag 62: Additional Data Field (Purpose, ASCII unaccented <= 95 chars per EMVCo 2-digit TLV)
        String cleanPurpose = sanitizeEmvAscii(request.getPurpose(), 95);
        if (!cleanPurpose.isBlank()) {
            StringBuilder addData = new StringBuilder();
            appendTlv(addData, "08", cleanPurpose);
            appendTlv(sb, "62", addData.toString());
        }

        // Tag 63: CRC16 Checksum
        sb.append("6304");
        String crc = calculateCrc16(sb.toString());
        sb.append(crc);

        return sb.toString();
    }

    private String resolveSenBankBin() {
        return bankRepository.findByCode("SENBANK")
                .map(Bank::getBin)
                .filter(bin -> bin != null && !bin.isBlank())
                .orElse(DEFAULT_SENBANK_BIN);
    }

    private String resolveBankBin(String rawBankBin) {
        if (rawBankBin == null || rawBankBin.isBlank()) {
            return resolveSenBankBin();
        }
        String trimmed = rawBankBin.trim();
        if (trimmed.matches("\\d+")) {
            return trimmed;
        }
        String upper = trimmed.toUpperCase(Locale.ROOT);
        if ("SENBANK".equals(upper) || "SENHONG".equals(upper) || "SEN_HONG".equals(upper)) {
            return resolveSenBankBin();
        }
        return bankRepository.findByCode(upper)
                .map(Bank::getBin)
                .filter(bin -> bin != null && !bin.isBlank())
                .orElseGet(() -> switch (upper) {
                    case "VCB" -> "970436";
                    case "MB", "MBB" -> "970422";
                    case "TCB" -> "970407";
                    case "CTG" -> "970415";
                    case "BIDV" -> "970418";
                    case "ACB" -> "970416";
                    case "VPB" -> "970432";
                    case "TPB" -> "970423";
                    case "STB" -> "970403";
                    case "HDB" -> "970437";
                    default -> trimmed;
                });
    }

    private String resolveBankName(String bankBin) {
        if (bankBin == null || bankBin.isBlank()) {
            return "Ví Sen Hồng (SenBank)";
        }
        return bankRepository.findByBin(bankBin)
                .or(() -> bankRepository.findByCode(bankBin.toUpperCase(Locale.ROOT)))
                .map(Bank::getShortName)
                .orElse(getFallbackBankName(bankBin));
    }

    private String normalizeBeneficiaryAccount(String rawAccount, String bankBin) {
        if (rawAccount == null) {
            return "";
        }
        String trimmed = rawAccount.trim();
        boolean isSenBank = DEFAULT_SENBANK_BIN.equals(bankBin) || "970488".equals(bankBin)
                || "SENBANK".equalsIgnoreCase(bankBin) || "SENHONG".equalsIgnoreCase(bankBin);
        String compact = trimmed.replaceAll("[\\s.\\-()]", "");
        if ((isSenBank || trimmed.startsWith("+84")) && PHONE_PATTERN.matcher(compact).matches()) {
            if (compact.startsWith("+84")) {
                return "0" + compact.substring(3);
            }
            if (compact.startsWith("84") && compact.length() == 11) {
                return "0" + compact.substring(2);
            }
            return compact;
        }
        return trimmed;
    }

    private String sanitizeEmvAscii(String raw, int maxLen) {
        if (raw == null || raw.isBlank()) {
            return "";
        }
        String replaced = raw.replace('đ', 'd').replace('Đ', 'D');
        String decomposed = Normalizer.normalize(replaced, Normalizer.Form.NFD);
        String noMarks = decomposed.replaceAll("\\p{InCombiningDiacriticalMarks}+", "");
        String asciiOnly = noMarks.replaceAll("[^\\x20-\\x7E]", " ").replaceAll("\\s+", " ").trim();
        if (asciiOnly.length() > maxLen) {
            return asciiOnly.substring(0, maxLen).trim();
        }
        return asciiOnly;
    }

    private void appendTlv(StringBuilder sb, String tag, String value) {
        if (value == null) return;
        byte[] bytes = value.getBytes(StandardCharsets.UTF_8);
        sb.append(tag);
        sb.append(String.format("%02d", bytes.length));
        sb.append(value);
    }

    private Map<String, String> parseTlv(String tlvData) {
        Map<String, String> result = new HashMap<>();
        byte[] bytes = tlvData.getBytes(StandardCharsets.UTF_8);
        int i = 0;

        while (i + 4 <= bytes.length) {
            String tag = new String(bytes, i, 2, StandardCharsets.UTF_8);
            int length;
            try {
                length = Integer.parseInt(new String(bytes, i + 2, 2, StandardCharsets.UTF_8));
            } catch (NumberFormatException e) {
                break;
            }

            if (length < 0 || i + 4 + length > bytes.length) {
                break;
            }

            String value = new String(bytes, i + 4, length, StandardCharsets.UTF_8);
            result.put(tag, value);
            i += 4 + length;
        }

        return result;
    }

    public static String calculateCrc16(String input) {
        int crc = 0xFFFF;
        int polynomial = 0x1021;
        byte[] bytes = input.getBytes(StandardCharsets.UTF_8);

        for (byte b : bytes) {
            for (int i = 0; i < 8; i++) {
                boolean bit = ((b >> (7 - i)) & 1) == 1;
                boolean c15 = ((crc >> 15) & 1) == 1;
                crc <<= 1;
                if (c15 ^ bit) {
                    crc ^= polynomial;
                }
            }
        }

        crc &= 0xFFFF;
        return String.format("%04X", crc);
    }

    private String renderQrImageBase64(String text, int width, int height) {
        try {
            QRCodeWriter qrCodeWriter = new QRCodeWriter();
            Map<EncodeHintType, Object> hints = new HashMap<>();
            hints.put(EncodeHintType.CHARACTER_SET, "UTF-8");
            hints.put(EncodeHintType.ERROR_CORRECTION, ErrorCorrectionLevel.M);
            hints.put(EncodeHintType.MARGIN, 1);

            BitMatrix bitMatrix = qrCodeWriter.encode(text, BarcodeFormat.QR_CODE, width, height, hints);
            ByteArrayOutputStream pngOutputStream = new ByteArrayOutputStream();
            MatrixToImageWriter.writeToStream(bitMatrix, "PNG", pngOutputStream);
            byte[] pngData = pngOutputStream.toByteArray();
            return "data:image/png;base64," + Base64.getEncoder().encodeToString(pngData);
        } catch (Exception e) {
            log.error("Lỗi khi render ảnh QR code: {}", e.getMessage());
            return "";
        }
    }

    private String getFallbackBankName(String bin) {
        return switch (bin.toUpperCase(Locale.ROOT)) {
            case "970436" -> "Vietcombank";
            case "970422" -> "MB Bank";
            case "970407" -> "Techcombank";
            case "970415" -> "VietinBank";
            case "970418" -> "BIDV";
            case "970423" -> "TPBank";
            case "970488", "970499", "SENBANK", "SENHONG" -> "Ví Sen Hồng (SenBank)";
            default -> "Ngân hàng liên kết (" + bin + ")";
        };
    }
}

