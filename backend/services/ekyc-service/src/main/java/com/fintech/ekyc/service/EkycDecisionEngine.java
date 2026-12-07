package com.fintech.ekyc.service;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.grpc.AiInferencePort.AuxFrameMatch;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.port.CameraAttestationPort.CameraAttestationResult;
import com.fintech.ekyc.port.PassiveAuthenticationPort.PassiveAuthResult;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.Collection;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Bộ quy tắc nghiệp vụ ngân hàng thuần túy cho quyết định eKYC (onboarding & QĐ 2345).
 * Không gọi mạng/AI ở đây; chỉ nhận điểm thô từ ai-inference-service để quyết định.
 */
@Component
@RequiredArgsConstructor
public class EkycDecisionEngine {

    private final EkycProperties properties;

    public record DecisionOutcome(
            String decision,       // APPROVED | MANUAL_REVIEW | REJECTED
            String errorCode,
            String errorMessage,
            String retryStep
    ) {}

    public boolean isDocumentExpired(String expiryRaw) {
        if (expiryRaw == null || expiryRaw.isBlank()) {
            return false;
        }
        String raw = expiryRaw.trim();
        LocalDate parsed = tryParseDate(raw);
        if (parsed == null) {
            return false;
        }
        return LocalDateTime.now().isAfter(LocalDateTime.of(parsed, LocalTime.of(23, 59, 59)));
    }

    private static LocalDate tryParseDate(String raw) {
        if (raw.contains("/") || raw.contains("-")) {
            List<DateTimeFormatter> fmts = List.of(
                    DateTimeFormatter.ofPattern("dd/MM/yyyy"),
                    DateTimeFormatter.ofPattern("dd-MM-yyyy"),
                    DateTimeFormatter.ISO_LOCAL_DATE,
                    DateTimeFormatter.ofPattern("yyyy/MM/dd"),
                    DateTimeFormatter.ofPattern("yyMMdd")
            );
            for (DateTimeFormatter fmt : fmts) {
                try {
                    return LocalDate.parse(raw, fmt);
                } catch (DateTimeParseException ignored) {
                }
            }
        }
        String digits = raw.replaceAll("[^0-9]", "");
        try {
            if (digits.length() == 6) {
                int yy = Integer.parseInt(digits.substring(0, 2));
                int mm = Integer.parseInt(digits.substring(2, 4));
                int dd = Integer.parseInt(digits.substring(4, 6));
                return LocalDate.of(2000 + yy, mm, dd);
            }
            if (digits.length() == 8) {
                if (digits.startsWith("19") || digits.startsWith("20")) {
                    return LocalDate.of(
                            Integer.parseInt(digits.substring(0, 4)),
                            Integer.parseInt(digits.substring(4, 6)),
                            Integer.parseInt(digits.substring(6, 8)));
                }
                return LocalDate.of(
                        Integer.parseInt(digits.substring(4, 8)),
                        Integer.parseInt(digits.substring(2, 4)),
                        Integer.parseInt(digits.substring(0, 2)));
            }
        } catch (Exception ignored) {
        }
        return null;
    }

    public boolean challengesSatisfied(List<String> issued, Object completedObj) {
        if (issued == null || issued.isEmpty()) {
            return true;
        }
        if (completedObj == null) {
            return false;
        }
        if (!(completedObj instanceof Collection<?> col)) {
            return false;
        }
        Set<String> completed = col.stream()
                .filter(java.util.Objects::nonNull)
                .map(v -> String.valueOf(v).trim().toLowerCase(Locale.ROOT))
                .filter(s -> !s.isEmpty())
                .collect(Collectors.toSet());
        return issued.stream().allMatch(ch -> completed.contains(ch.trim().toLowerCase(Locale.ROOT)));
    }

    public DecisionOutcome evaluatePreChecks(
            PassiveAuthResult passiveAuth,
            CameraAttestationResult cameraAttestation) {
        if (cameraAttestation != null && !cameraAttestation.passed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    nonEmpty(cameraAttestation.errorCode(), "EKYC_CAMERA_ATTESTATION_FAILED"),
                    nonEmpty(cameraAttestation.errorMessage(),
                            "Không xác thực được camera phần cứng hợp lệ (nghi vấn camera ảo hoặc can thiệp luồng ảnh)."),
                    nonEmpty(cameraAttestation.retryStep(), "SELFIE")
            );
        }
        if (passiveAuth != null && !passiveAuth.passed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    nonEmpty(passiveAuth.errorCode(), "EKYC_NFC_PA_FAILED"),
                    nonEmpty(passiveAuth.errorMessage(),
                            "Chữ ký số chip CCCD (Passive Authentication) không hợp lệ hoặc bị giả mạo."),
                    "NONE"
            );
        }
        return null;
    }

    public DecisionOutcome evaluateOnboarding(
            LivenessResult liveness,
            FaceMatchResult match,
            boolean isDocExpired,
            boolean clientChallengesSatisfied) {
        return evaluateOnboarding(liveness, match, isDocExpired, clientChallengesSatisfied, null, null);
    }

    public DecisionOutcome evaluateOnboarding(
            LivenessResult liveness,
            FaceMatchResult match,
            boolean isDocExpired,
            boolean clientChallengesSatisfied,
            PassiveAuthResult passiveAuth,
            CameraAttestationResult cameraAttestation) {

        DecisionOutcome preOutcome = evaluatePreChecks(passiveAuth, cameraAttestation);
        if (preOutcome != null) {
            return preOutcome;
        }

        if (!liveness.faceDetected()) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_NO_FACE",
                    "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng.",
                    "SELFIE"
            );
        }
        if (liveness.hasCompetingFace() || (match != null && match.hasCompetingFace())) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_MULTIPLE_FACES",
                    "Phát hiện nhiều khuôn mặt trong khung xác thực. Vui lòng thực hiện lại ở nơi chỉ có một người.",
                    "SELFIE"
            );
        }
        if (!liveness.qualityPassed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    nonEmpty(liveness.qualityErrorCode(), "EKYC_POOR_QUALITY"),
                    nonEmpty(liveness.qualityErrorMessage(), "Chất lượng ảnh không đạt tiêu chuẩn sinh trắc học."),
                    "SELFIE"
            );
        }
        if (isDocExpired) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_EXPIRED_DOCUMENT",
                    "Thẻ Căn cước công dân của bạn đã hết hạn sử dụng theo quy định của pháp luật.",
                    "NONE"
            );
        }
        if (!liveness.padLevel2Passed() && liveness.padErrorCode() != null && !liveness.padErrorCode().isBlank()) {
            return new DecisionOutcome(
                    "REJECTED",
                    liveness.padErrorCode(),
                    nonEmpty(liveness.padErrorMessage(), "Cảnh báo bảo mật PAD Level 2: Phát hiện dấu hiệu giả mạo."),
                    "SELFIE"
            );
        }
        if (!liveness.isLive() && liveness.livenessScore() <= 0.40) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_SPOOF_DETECTED",
                    "Cảnh báo bảo mật: Phát hiện dấu hiệu giả mạo màn hình hoặc ảnh in.",
                    "SELFIE"
            );
        }
        if (match == null || match.similarity() == null) {
            if (match != null && !match.referenceFaceDetected()) {
                return new DecisionOutcome(
                        "REJECTED",
                        "EKYC_DOCUMENT_NO_FACE",
                        "Không tìm thấy ảnh chân dung trên thẻ CCCD hoặc chip. Vui lòng chụp rõ nét mặt trước thẻ hoặc đọc chip NFC.",
                        "CARD_FRONT"
                );
            }
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_NO_FACE",
                    "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng.",
                    "SELFIE"
            );
        }

        double sim = match.similarity();
        boolean auxFailed = match.auxFrames().stream().anyMatch(a -> !a.matched());
        if (auxFailed) {
            if (sim >= properties.getAutoApproveThreshold()) {
                return new DecisionOutcome(
                        "MANUAL_REVIEW",
                        "EKYC_AUX_FRAME_INCONCLUSIVE",
                        "Ảnh selfie khớp với CCCD nhưng khung hình thử thách chưa đủ độ tin cậy. Hồ sơ chuyển chuyên viên hậu kiểm.",
                        "NONE"
                );
            }
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_IDENTITY_SWAP_SUSPECTED",
                    nonEmpty(match.reason(), "Phát hiện khung hình phụ không khớp chủ thể."),
                    "SELFIE"
            );
        }

        if (sim < properties.getManualReviewThreshold()) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_FACE_MISMATCH",
                    String.format(Locale.US, "Khuôn mặt selfie không trùng khớp với ảnh CCCD (Độ tương đồng: %.2f).", sim),
                    "SELFIE"
            );
        }
        if (!clientChallengesSatisfied || !liveness.activeChallengesPassed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_LIVENESS_CHALLENGE_FAILED",
                    nonEmpty(liveness.challengeErrorMessage(),
                            "Chưa hoàn thành đủ thử thách cử động khuôn mặt theo phiên xác thực."),
                    "SELFIE"
            );
        }

        if (sim >= properties.getAutoApproveThreshold() && liveness.isLive()) {
            return new DecisionOutcome("APPROVED", null, null, null);
        }

        return new DecisionOutcome(
                "MANUAL_REVIEW",
                "EKYC_MANUAL_REVIEW",
                "Hồ sơ chuyển sang chuyên viên hậu kiểm do tín hiệu sinh trắc ở mức ranh giới.",
                "NONE"
        );
    }

    public DecisionOutcome evaluateTransactionFaceVerify(
            LivenessResult liveness,
            FaceMatchResult match,
            boolean clientChallengesSatisfied) {
        return evaluateTransactionFaceVerify(liveness, match, clientChallengesSatisfied, null);
    }

    public DecisionOutcome evaluateTransactionFaceVerify(
            LivenessResult liveness,
            FaceMatchResult match,
            boolean clientChallengesSatisfied,
            CameraAttestationResult cameraAttestation) {

        DecisionOutcome preOutcome = evaluatePreChecks(null, cameraAttestation);
        if (preOutcome != null) {
            return preOutcome;
        }

        if (!liveness.faceDetected()) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_NO_FACE",
                    "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng.",
                    "SELFIE"
            );
        }
        if (liveness.hasCompetingFace() || (match != null && match.hasCompetingFace())) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_MULTIPLE_FACES",
                    "Phát hiện nhiều khuôn mặt trong khung xác thực. Vui lòng thực hiện lại ở nơi chỉ có một người.",
                    "SELFIE"
            );
        }
        if (!liveness.qualityPassed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    nonEmpty(liveness.qualityErrorCode(), "EKYC_POOR_QUALITY"),
                    nonEmpty(liveness.qualityErrorMessage(), "Chất lượng ảnh không đạt tiêu chuẩn sinh trắc học."),
                    "SELFIE"
            );
        }
        if (!clientChallengesSatisfied || !liveness.activeChallengesPassed()) {
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_LIVENESS_CHALLENGE_FAILED",
                    nonEmpty(liveness.challengeErrorMessage(), "Chưa hoàn thành đủ thử thách cử động khuôn mặt."),
                    "SELFIE"
            );
        }
        if (!liveness.isLive()) {
            return new DecisionOutcome(
                    "REJECTED",
                    nonEmpty(liveness.padErrorCode(), "EKYC_SPOOF_DETECTED"),
                    nonEmpty(liveness.padErrorMessage(),
                            "Không vượt qua kiểm tra người thật (anti-spoofing). Vui lòng thực hiện lại trong ánh sáng tự nhiên."),
                    "SELFIE"
            );
        }
        double txThresh = properties.getTransactionFaceMatchThreshold() > 0
                ? properties.getTransactionFaceMatchThreshold()
                : properties.getFaceMatchThreshold();
        if (match == null || match.similarity() == null || !match.matched() || match.similarity() < txThresh) {
            if (match != null && match.auxFrames().stream().anyMatch(a -> !a.matched())) {
                return new DecisionOutcome(
                        "REJECTED",
                        "EKYC_IDENTITY_SWAP_SUSPECTED",
                        nonEmpty(match.reason(), "Phát hiện khung hình phụ không khớp chủ thể."),
                        "SELFIE"
                );
            }
            double sim = match != null && match.similarity() != null ? match.similarity() : 0.0;
            return new DecisionOutcome(
                    "REJECTED",
                    "EKYC_FACE_MISMATCH",
                    String.format(Locale.US, "Khuôn mặt không trùng khớp với dữ liệu eKYC đã đăng ký (Độ tương đồng: %.2f).", sim),
                    "SELFIE"
            );
        }
        return new DecisionOutcome("APPROVED", null, null, null);
    }

    private static String nonEmpty(String val, String fallback) {
        return val != null && !val.isBlank() ? val : fallback;
    }
}
