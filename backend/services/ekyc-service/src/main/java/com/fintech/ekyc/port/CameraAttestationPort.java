package com.fintech.ekyc.port;

import java.util.Map;

/**
 * Port kiểm định phần cứng camera & chống tiêm luồng video/ảnh giả (Anti-Injection).
 * Gate 0 giữ interface + fallback no-op; AI-2 cung cấp bean {@code @Primary} trong {@code com.fintech.ekyc.attestation}.
 */
public interface CameraAttestationPort {

    enum Status {
        VERIFIED,
        SKIPPED,
        REJECTED
    }

    record CameraAttestationResult(
            boolean passed,
            Status status,
            String errorCode,
            String errorMessage,
            String retryStep,
            Map<String, Object> diagnostics
    ) {
        public static CameraAttestationResult skipped(String reason) {
            return new CameraAttestationResult(
                    true,
                    Status.SKIPPED,
                    null,
                    reason,
                    null,
                    Map.of("mode", "noop_or_skipped", "reason", reason != null ? reason : "")
            );
        }
    }

    CameraAttestationResult validate(
            Map<String, Object> cameraAttestation,
            int auxFrameCount,
            String purpose
    );

    default CameraAttestationResult validateWithMedia(
            Map<String, Object> cameraAttestation,
            int auxFrameCount,
            String purpose,
            String selfieSha256) {
        return validate(cameraAttestation, auxFrameCount, purpose);
    }
}
