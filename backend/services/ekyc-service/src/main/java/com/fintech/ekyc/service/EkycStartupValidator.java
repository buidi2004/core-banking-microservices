package com.fintech.ekyc.service;

import com.fintech.ekyc.config.EkycProperties;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

@Slf4j
@Component
@RequiredArgsConstructor
public class EkycStartupValidator {

    private final EkycProperties properties;

    @EventListener(ApplicationReadyEvent.class)
    public void validateSecurityConfig() {
        boolean weakInternalKey = properties.getInternalApiKey() == null || properties.getInternalApiKey().length() < 32;
        boolean weakProofKey = properties.getProofSigningKey() == null || properties.getProofSigningKey().length() < 32;

        if (!properties.isRequireAuthHeader()) {
            if (weakInternalKey || weakProofKey) {
                log.error("[CRITICAL SECURITY WARNING] ekyc-service đang chạy với REQUIRE_AUTH_HEADER=false và khóa nội bộ/ký proof < 32 ký tự. Chỉ dùng cho môi trường dev/test!");
            }
            return;
        }
        if (weakInternalKey) {
            throw new IllegalStateException("EKYC_INTERNAL_API_KEY phải có tối thiểu 32 ký tự khi bật xác thực gateway");
        }
        if (weakProofKey) {
            throw new IllegalStateException("EKYC_PROOF_SIGNING_KEY phải có tối thiểu 32 ký tự khi bật xác thực gateway");
        }
        if (!properties.getCamera().getAttestation().isStrictMode()
                || !properties.getNfc().getCsca().isStrictMode()) {
            log.warn("[SECURITY WARNING] Đang bật REQUIRE_AUTH_HEADER=true nhưng strict-mode chưa bật đầy đủ (cameraAttestationStrict={}, nfcCscaStrict={}). Hãy bật EKYC_CAMERA_ATTESTATION_STRICT=true và EKYC_NFC_CSCA_STRICT=true trên production!",
                    properties.getCamera().getAttestation().isStrictMode(),
                    properties.getNfc().getCsca().isStrictMode());
        }
    }
}
