package com.fintech.ekyc.crypto;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import javax.crypto.AEADBadTagException;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.OAEPParameterSpec;
import javax.crypto.spec.PSource;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.interfaces.RSAPrivateKey;
import java.security.spec.MGF1ParameterSpec;
import java.security.spec.PKCS8EncodedKeySpec;
import java.util.Base64;
import java.util.Map;

/**
 * Giải mã payload lai chuẩn ngân hàng (RSA-OAEP-SHA256 + AES-256-GCM) từ Mobile SDK.
 * Khóa riêng RSA chỉ tồn tại ở ekyc-service; ai-inference-service không bao giờ giữ khóa này.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class HybridPayloadDecryptor {

    private static final OAEPParameterSpec OAEP_SHA256_SPEC = new OAEPParameterSpec(
            "SHA-256",
            "MGF1",
            MGF1ParameterSpec.SHA256,
            PSource.PSpecified.DEFAULT
    );

    private final EkycProperties properties;
    private final ObjectMapper objectMapper;
    private volatile RSAPrivateKey privateKey;

    @PostConstruct
    public void init() {
        Path primary = Path.of(properties.getRsaPrivateKeyPath());
        Path legacyRoot = Path.of("backend/services/ekyc-ai-service/certs/ekyc_private.pem");
        Path legacyModule = Path.of("../ekyc-ai-service/certs/ekyc_private.pem");
        Path chosen = Files.exists(primary) ? primary
                : (Files.exists(legacyRoot) ? legacyRoot
                : (Files.exists(legacyModule) ? legacyModule : null));
        if (chosen != null) {
            this.privateKey = loadPrivateKey(chosen);
            log.info("Đã nạp RSA private key cho ekyc-service từ {}", chosen.normalize());
        } else {
            log.warn("Không tìm thấy RSA private key tại {} (hay fallback legacy certs/) — giải mã hybrid chỉ khả dụng khi cấu hình key", primary);
        }
    }

    public void setPrivateKey(RSAPrivateKey key) {
        this.privateKey = key;
    }

    public static RSAPrivateKey loadPrivateKey(Path pemPath) {
        try {
            String pem = Files.readString(pemPath, StandardCharsets.UTF_8);
            String cleaned = pem
                    .replace("-----BEGIN PRIVATE KEY-----", "")
                    .replace("-----END PRIVATE KEY-----", "")
                    .replaceAll("\\s+", "");
            byte[] der = Base64.getDecoder().decode(cleaned);
            PrivateKey key = KeyFactory.getInstance("RSA").generatePrivate(new PKCS8EncodedKeySpec(der));
            if (!(key instanceof RSAPrivateKey rsa)) {
                throw new IllegalStateException("Khóa không phải RSA private key");
            }
            return rsa;
        } catch (Exception e) {
            throw new IllegalStateException("Không thể nạp RSA private key từ " + pemPath, e);
        }
    }

    public Map<String, Object> decryptJsonPayload(
            String sessionId,
            String wrappedKeyB64,
            String nonceB64,
            String ciphertextB64) {
        RSAPrivateKey key = this.privateKey;
        if (key == null) {
            throw new EkycCryptoException("RSA private key chưa được cấu hình trên ekyc-service");
        }
        byte[] aesKey = unwrapAesKey(key, wrappedKeyB64);
        byte[] plaintext = decryptAesGcm(aesKey, nonceB64, ciphertextB64, bindSessionAad(sessionId));
        if (plaintext.length > properties.getMaxDecryptedBytes()) {
            throw new EkycCryptoException("Payload vượt giới hạn dung lượng cho phép");
        }
        try {
            return objectMapper.readValue(plaintext, new TypeReference<>() {});
        } catch (Exception e) {
            throw new EkycCryptoException("Payload nội bộ không phải JSON object hợp lệ", e);
        }
    }

    public static byte[] bindSessionAad(String sessionId) {
        return ("ekyc-session:" + sessionId).getBytes(StandardCharsets.UTF_8);
    }

    public static byte[] unwrapAesKey(RSAPrivateKey key, String wrappedKeyB64) {
        try {
            byte[] wrapped = Base64.getDecoder().decode(wrappedKeyB64);
            int expectedLen = key.getModulus().bitLength() / 8;
            if (wrapped.length != expectedLen) {
                throw new EkycCryptoException("Độ dài wrappedKey không khớp kích thước khóa RSA");
            }
            Cipher rsa = Cipher.getInstance("RSA/ECB/OAEPPadding");
            rsa.init(Cipher.DECRYPT_MODE, key, OAEP_SHA256_SPEC);
            return rsa.doFinal(wrapped);
        } catch (EkycCryptoException e) {
            throw e;
        } catch (Exception e) {
            throw new EkycCryptoException("Không thể giải bọc khóa phiên RSA-OAEP", e);
        }
    }

    public static byte[] decryptAesGcm(byte[] aesKey, String nonceB64, String ciphertextB64, byte[] aad) {
        try {
            byte[] nonce = Base64.getDecoder().decode(nonceB64);
            byte[] ciphertext = Base64.getDecoder().decode(ciphertextB64);
            if (nonce.length != 12) {
                throw new EkycCryptoException("Nonce phải 12 byte theo chuẩn AES-GCM");
            }
            if (aesKey.length != 32) {
                throw new EkycCryptoException("Khóa phiên phải là AES-256 (32 byte)");
            }
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, new SecretKeySpec(aesKey, "AES"), new GCMParameterSpec(128, nonce));
            if (aad != null) {
                cipher.updateAAD(aad);
            }
            return cipher.doFinal(ciphertext);
        } catch (AEADBadTagException e) {
            throw new EkycCryptoException("Xác thực GCM thất bại — payload bị thay đổi", e);
        } catch (EkycCryptoException e) {
            throw e;
        } catch (Exception e) {
            throw new EkycCryptoException("Định dạng AES-GCM payload không hợp lệ", e);
        }
    }
}
