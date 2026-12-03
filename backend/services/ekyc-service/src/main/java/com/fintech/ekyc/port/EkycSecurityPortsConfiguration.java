package com.fintech.ekyc.port;

import org.springframework.boot.autoconfigure.condition.ConditionalOnMissingBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * Đăng ký adapter no-op mặc định cho Passive Authentication và Camera Attestation ở Gate 0.
 * Khi AI-1 và AI-2 cung cấp bean {@code @Primary} tương ứng, các fallback này tự nhường quyền.
 */
@Configuration
public class EkycSecurityPortsConfiguration {

    @Bean
    @ConditionalOnMissingBean(PassiveAuthenticationPort.class)
    public PassiveAuthenticationPort noopPassiveAuthenticationPort() {
        return (paEvidence, nfcData, chipBytes) ->
                PassiveAuthenticationPort.PassiveAuthResult.skipped("Gate 0 no-op passive authentication fallback");
    }

    @Bean
    @ConditionalOnMissingBean(CameraAttestationPort.class)
    public CameraAttestationPort noopCameraAttestationPort() {
        return (cameraAttestation, auxFrameCount, purpose) ->
                CameraAttestationPort.CameraAttestationResult.skipped("Gate 0 no-op camera attestation fallback");
    }
}
