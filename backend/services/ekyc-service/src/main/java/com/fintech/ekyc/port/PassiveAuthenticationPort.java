package com.fintech.ekyc.port;

import java.util.List;
import java.util.Map;

/**
 * Port xác thực thụ động (ICAO 9303 Passive Authentication) cho dữ liệu chip NFC CCCD.
 * Gate 0 giữ interface + fallback no-op; AI-1 cung cấp bean {@code @Primary} trong {@code com.fintech.ekyc.nfc}.
 */
public interface PassiveAuthenticationPort {

    enum Status {
        VERIFIED,
        SKIPPED,
        UNTRUSTED_CSCA,
        TAMPERED,
        PHOTO_MISMATCH,
        INVALID_EVIDENCE
    }

    record PassiveAuthResult(
            boolean passed,
            Status status,
            String errorCode,
            String errorMessage,
            String dscSubject,
            String cscaSubject,
            List<String> verifiedDataGroups,
            Map<String, Object> diagnostics
    ) {
        public static PassiveAuthResult skipped(String reason) {
            return new PassiveAuthResult(
                    true,
                    Status.SKIPPED,
                    null,
                    reason,
                    null,
                    null,
                    List.of(),
                    Map.of("mode", "noop_or_skipped", "reason", reason != null ? reason : "")
            );
        }
    }

    PassiveAuthResult verify(
            Map<String, Object> paEvidence,
            Map<String, Object> nfcData,
            byte[] chipBytes
    );
}
