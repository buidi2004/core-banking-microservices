package com.fintech.ekyc.crypto;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import org.springframework.stereotype.Component;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.List;

/**
 * Mã hóa AES-256-GCM ở mức ứng dụng cho vector template sinh trắc học trong gallery.
 */
@Component
public class TemplateCryptoService {

    private static final String PREFIX = "v1:";
    private static final int IV_BYTES = 12;
    private static final int TAG_BITS = 128;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final EkycProperties properties;
    private final ObjectMapper objectMapper;

    public TemplateCryptoService(EkycProperties properties, ObjectMapper objectMapper) {
        this.properties = properties;
        this.objectMapper = objectMapper;
    }

    public String encryptEmbedding(List<Double> embedding) {
        if (embedding == null || embedding.isEmpty()) {
            throw new IllegalArgumentException("Embedding rỗng");
        }
        try {
            byte[] keyBytes = deriveAesKey();
            byte[] iv = new byte[IV_BYTES];
            RANDOM.nextBytes(iv);

            byte[] plaintext = objectMapper.writeValueAsBytes(embedding);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(keyBytes, "AES"), new GCMParameterSpec(TAG_BITS, iv));
            byte[] ct = cipher.doFinal(plaintext);

            return PREFIX
                    + Base64.getEncoder().encodeToString(iv)
                    + ":"
                    + Base64.getEncoder().encodeToString(ct);
        } catch (Exception e) {
            throw new IllegalStateException("Không thể mã hóa biometric template", e);
        }
    }

    public List<Double> decryptEmbedding(String envelope) {
        if (envelope == null || !envelope.startsWith(PREFIX)) {
            throw new IllegalStateException("Định dạng biometric template mã hóa không hợp lệ");
        }
        String[] parts = envelope.substring(PREFIX.length()).split(":");
        if (parts.length != 2) {
            throw new IllegalStateException("Envelope biometric template sai cấu trúc");
        }
        try {
            byte[] iv = Base64.getDecoder().decode(parts[0]);
            byte[] ct = Base64.getDecoder().decode(parts[1]);
            byte[] keyBytes = deriveAesKey();

            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, new SecretKeySpec(keyBytes, "AES"), new GCMParameterSpec(TAG_BITS, iv));
            byte[] plaintext = cipher.doFinal(ct);
            return objectMapper.readValue(plaintext, new TypeReference<>() {});
        } catch (Exception e) {
            throw new IllegalStateException("Không thể giải mã biometric template (nghi vấn giả mạo dữ liệu)", e);
        }
    }

    private byte[] deriveAesKey() throws Exception {
        String raw = properties.getTemplateEncryptionKey();
        if (raw == null || raw.isBlank()) {
            raw = properties.getProofSigningKey();
        }
        if (raw == null || raw.isBlank()) {
            raw = "senhong-dev-template-fallback-key-2026";
        }
        return MessageDigest.getInstance("SHA-256").digest(raw.getBytes(StandardCharsets.UTF_8));
    }
}
