package com.fintech.ekyc.port;

import java.util.Map;

/**
 * Port xác minh Google Play Integrity token (ràng buộc phiên Android bằng nonce = sha256(sessionId)).
 */
public interface PlayIntegrityPort {

    enum Status {
        VERIFIED,
        REJECTED,
        SKIPPED
    }

    record PlayIntegrityResult(
            boolean passed,
            Status status,
            String errorCode,
            String errorMessage,
            Map<String, Object> diagnostics
    ) {
        public static PlayIntegrityResult skipped(String reason) {
            return new PlayIntegrityResult(
                    true,
                    Status.SKIPPED,
                    null,
                    reason,
                    Map.of("mode", "skipped", "reason", reason != null ? reason : "")
            );
        }
    }

    PlayIntegrityResult verify(String platform, String integrityToken, String sessionId);
}
