package com.fintech.ekyc.service;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.grpc.AiInferencePort.AuxFrameMatch;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.port.CameraAttestationPort;
import com.fintech.ekyc.port.CameraAttestationPort.CameraAttestationResult;
import com.fintech.ekyc.port.PassiveAuthenticationPort;
import com.fintech.ekyc.port.PassiveAuthenticationPort.PassiveAuthResult;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Bao phủ đầy đủ các nhánh quyết định nghiệp vụ của {@link EkycDecisionEngine}
 * (14 nhánh onboarding + nhánh giao dịch QĐ 2345 + kiểm tra challenge fail-closed).
 */
class EkycDecisionEngineTest {

    private EkycDecisionEngine engine;

    @BeforeEach
    void setUp() {
        EkycProperties props = new EkycProperties();
        props.setManualReviewThreshold(0.40);
        props.setFaceMatchThreshold(0.42);
        props.setAutoApproveThreshold(0.52);
        props.setLivenessThreshold(0.60);
        engine = new EkycDecisionEngine(props);
    }

    // -------------------------------------------------------------------------
    // 14 nhánh evaluateOnboarding
    // -------------------------------------------------------------------------

    @Test
    void onboardingBranch1_cameraAttestationFailed_rejected() {
        var camFail = new CameraAttestationResult(
                false, CameraAttestationPort.Status.REJECTED,
                "EKYC_VIRTUAL_CAMERA_DETECTED", "Camera ảo", "SELFIE", Map.of());
        var out = engine.evaluateOnboarding(liveOk(), matchOk(0.90), false, true, paOk(), camFail);
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_VIRTUAL_CAMERA_DETECTED", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch2_passiveAuthFailed_rejected() {
        var paFail = new PassiveAuthResult(
                false, PassiveAuthenticationPort.Status.TAMPERED,
                "EKYC_NFC_PA_FAILED", "Chữ ký chip không hợp lệ", "DSC", "CSCA", List.of(), Map.of());
        var out = engine.evaluateOnboarding(liveOk(), matchOk(0.90), false, true, paFail, camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_NFC_PA_FAILED", out.errorCode());
        assertEquals("NONE", out.retryStep());
    }

    @Test
    void onboardingBranch3_noFaceDetected_rejected() {
        var noFace = new LivenessResult(
                false, 0, false, false, 0.0, 0.60,
                true, "", "", true, "", "",
                true, "", 10, List.of(), Map.of());
        var out = engine.evaluateOnboarding(noFace, matchOk(0.90), false, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_NO_FACE", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch4_competingFaceInLivenessOrMatch_rejected() {
        var livenessCompeting = new LivenessResult(
                true, 2, true, true, 0.92, 0.60,
                true, "", "", true, "", "",
                true, "", 10, List.of(), Map.of());
        var out1 = engine.evaluateOnboarding(livenessCompeting, matchOk(0.90), false, true, paOk(), camOk());
        assertEquals("REJECTED", out1.decision());
        assertEquals("EKYC_MULTIPLE_FACES", out1.errorCode());

        var matchCompeting = new FaceMatchResult(
                true, 0.90, 0.42, "ok", true, true, true,
                List.of(), List.of(), List.of(), 10, List.of());
        var out2 = engine.evaluateOnboarding(liveOk(), matchCompeting, false, true, paOk(), camOk());
        assertEquals("REJECTED", out2.decision());
        assertEquals("EKYC_MULTIPLE_FACES", out2.errorCode());
    }

    @Test
    void onboardingBranch5_poorQuality_rejected() {
        var badQuality = new LivenessResult(
                true, 1, false, true, 0.90, 0.60,
                true, "", "", false, "EKYC_BLURRY_IMAGE", "Ảnh bị mờ",
                true, "", 10, List.of(), Map.of());
        var out = engine.evaluateOnboarding(badQuality, matchOk(0.90), false, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_BLURRY_IMAGE", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch6_expiredDocument_rejected() {
        var out = engine.evaluateOnboarding(liveOk(), matchOk(0.90), true, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_EXPIRED_DOCUMENT", out.errorCode());
        assertEquals("NONE", out.retryStep());
    }

    @Test
    void onboardingBranch7_padLevel2Failed_rejected() {
        var padFail = new LivenessResult(
                true, 1, false, false, 0.70, 0.60,
                false, "EKYC_REPLAY_MOIRE_DETECTED", "Phát hiện vân moire",
                true, "", "", true, "", 10, List.of(), Map.of());
        var out = engine.evaluateOnboarding(padFail, matchOk(0.90), false, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_REPLAY_MOIRE_DETECTED", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch8_lowLivenessScoreSpoof_rejected() {
        var spoof = new LivenessResult(
                true, 1, false, false, 0.35, 0.60,
                true, "", "", true, "", "",
                true, "", 10, List.of(), Map.of());
        var out = engine.evaluateOnboarding(spoof, matchOk(0.90), false, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_SPOOF_DETECTED", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch9_missingReferenceFace_vs_missingSelfieSimilarity_rejected() {
        var noRefFace = new FaceMatchResult(
                false, null, 0.42, "no ref face",
                false, false, false, List.of(), List.of(), List.of(), 10, List.of());
        var outRef = engine.evaluateOnboarding(liveOk(), noRefFace, false, true, paOk(), camOk());
        assertEquals("REJECTED", outRef.decision());
        assertEquals("EKYC_DOCUMENT_NO_FACE", outRef.errorCode());
        assertEquals("CARD_FRONT", outRef.retryStep());

        var noSelfieSim = new FaceMatchResult(
                false, null, 0.42, "no selfie face",
                false, true, false, List.of(), List.of(), List.of(), 10, List.of());
        var outSelfie = engine.evaluateOnboarding(liveOk(), noSelfieSim, false, true, paOk(), camOk());
        assertEquals("REJECTED", outSelfie.decision());
        assertEquals("EKYC_NO_FACE", outSelfie.errorCode());
        assertEquals("SELFIE", outSelfie.retryStep());
    }

    @Test
    void onboardingBranch10_auxFrameFailed_highSimManualReview_lowSimRejected() {
        var auxFailHighSim = new FaceMatchResult(
                true, 0.65, 0.42, "aux mismatch",
                true, true, false,
                List.of(new AuxFrameMatch(0, true, false, 0.21, "aux mismatch")),
                List.of(), List.of(), 10, List.of());
        var outReview = engine.evaluateOnboarding(liveOk(), auxFailHighSim, false, true, paOk(), camOk());
        assertEquals("MANUAL_REVIEW", outReview.decision());
        assertEquals("EKYC_AUX_FRAME_INCONCLUSIVE", outReview.errorCode());
        assertEquals("NONE", outReview.retryStep());

        var auxFailLowSim = new FaceMatchResult(
                false, 0.48, 0.42, "nghi vấn đánh tráo",
                true, true, false,
                List.of(new AuxFrameMatch(0, true, false, 0.18, "aux mismatch")),
                List.of(), List.of(), 10, List.of());
        var outReject = engine.evaluateOnboarding(liveOk(), auxFailLowSim, false, true, paOk(), camOk());
        assertEquals("REJECTED", outReject.decision());
        assertEquals("EKYC_IDENTITY_SWAP_SUSPECTED", outReject.errorCode());
        assertEquals("SELFIE", outReject.retryStep());
    }

    @Test
    void onboardingBranch11_similarityBelowManualThreshold_rejected() {
        var out = engine.evaluateOnboarding(liveOk(), matchOk(0.39), false, true, paOk(), camOk());
        assertEquals("REJECTED", out.decision());
        assertEquals("EKYC_FACE_MISMATCH", out.errorCode());
        assertEquals("SELFIE", out.retryStep());
    }

    @Test
    void onboardingBranch12_activeChallengesFailed_clientOrServer_rejected() {
        var outClientFail = engine.evaluateOnboarding(liveOk(), matchOk(0.85), false, false, paOk(), camOk());
        assertEquals("REJECTED", outClientFail.decision());
        assertEquals("EKYC_LIVENESS_CHALLENGE_FAILED", outClientFail.errorCode());

        var serverChallengeFail = new LivenessResult(
                true, 1, false, true, 0.92, 0.60,
                true, "", "", true, "", "",
                false, "Không thấy xoay đầu", 10, List.of(), Map.of());
        var outServerFail = engine.evaluateOnboarding(serverChallengeFail, matchOk(0.85), false, true, paOk(), camOk());
        assertEquals("REJECTED", outServerFail.decision());
        assertEquals("EKYC_LIVENESS_CHALLENGE_FAILED", outServerFail.errorCode());
    }

    @Test
    void onboardingBranch13_highSimAndLive_approved() {
        var out = engine.evaluateOnboarding(liveOk(), matchOk(0.52), false, true, paOk(), camOk());
        assertEquals("APPROVED", out.decision());
        assertNull(out.errorCode());
    }

    @Test
    void onboardingBranch14_borderlineSimOrBorderlineLiveness_manualReview() {
        var outBorderSim = engine.evaluateOnboarding(liveOk(), matchOk(0.45), false, true, paOk(), camOk());
        assertEquals("MANUAL_REVIEW", outBorderSim.decision());
        assertEquals("EKYC_MANUAL_REVIEW", outBorderSim.errorCode());

        var borderLive = new LivenessResult(
                true, 1, false, false, 0.50, 0.60,
                true, "", "", true, "", "",
                true, "", 10, List.of(), Map.of());
        var outBorderLive = engine.evaluateOnboarding(borderLive, matchOk(0.80), false, true, paOk(), camOk());
        assertEquals("MANUAL_REVIEW", outBorderLive.decision());
        assertEquals("EKYC_MANUAL_REVIEW", outBorderLive.errorCode());
    }

    // -------------------------------------------------------------------------
    // QĐ 2345 Transaction Face Verify + challengesSatisfied fail-closed
    // -------------------------------------------------------------------------

    @Test
    void transactionFaceVerify_coversAllRejectionAndApprovalBranches() {
        var camFail = new CameraAttestationResult(
                false, CameraAttestationPort.Status.REJECTED,
                "EKYC_CAMERA_INJECTION_SUSPECTED", "Injection", "SELFIE", Map.of());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED",
                engine.evaluateTransactionFaceVerify(liveOk(), matchOk(0.85), true, camFail).errorCode());

        var noFace = new LivenessResult(
                false, 0, false, false, 0.0, 0.60,
                true, "", "", true, "", "", true, "", 10, List.of(), Map.of());
        assertEquals("EKYC_NO_FACE",
                engine.evaluateTransactionFaceVerify(noFace, matchOk(0.85), true, camOk()).errorCode());

        var badQuality = new LivenessResult(
                true, 1, false, true, 0.90, 0.60,
                true, "", "", false, "EKYC_DARK_IMAGE", "Quá tối", true, "", 10, List.of(), Map.of());
        assertEquals("EKYC_DARK_IMAGE",
                engine.evaluateTransactionFaceVerify(badQuality, matchOk(0.85), true, camOk()).errorCode());

        assertEquals("EKYC_LIVENESS_CHALLENGE_FAILED",
                engine.evaluateTransactionFaceVerify(liveOk(), matchOk(0.85), false, camOk()).errorCode());

        var spoof = new LivenessResult(
                true, 1, false, false, 0.45, 0.60,
                true, "", "", true, "", "", true, "", 10, List.of(), Map.of());
        assertEquals("EKYC_SPOOF_DETECTED",
                engine.evaluateTransactionFaceVerify(spoof, matchOk(0.85), true, camOk()).errorCode());

        var auxSwap = new FaceMatchResult(
                false, 0.35, 0.42, "swap", true, true, false,
                List.of(new AuxFrameMatch(0, true, false, 0.15, "swap")),
                List.of(), List.of(), 10, List.of());
        assertEquals("EKYC_IDENTITY_SWAP_SUSPECTED",
                engine.evaluateTransactionFaceVerify(liveOk(), auxSwap, true, camOk()).errorCode());

        var mismatch = new FaceMatchResult(
                false, 0.30, 0.42, "mismatch", true, true, false,
                List.of(), List.of(), List.of(), 10, List.of());
        assertEquals("EKYC_FACE_MISMATCH",
                engine.evaluateTransactionFaceVerify(liveOk(), mismatch, true, camOk()).errorCode());

        var approved = engine.evaluateTransactionFaceVerify(liveOk(), matchOk(0.85), true, camOk());
        assertEquals("APPROVED", approved.decision());
    }

    @Test
    void challengesSatisfied_isFailClosedWhenChallengesIssuedAndCompletedMissing() {
        assertFalse(engine.challengesSatisfied(List.of("blink", "smile"), null));
        assertFalse(engine.challengesSatisfied(List.of("blink"), "blink"));
        assertFalse(engine.challengesSatisfied(List.of("blink", "smile"), List.of("blink")));
        assertTrue(engine.challengesSatisfied(List.of("blink", "smile"), List.of("BLINK", " smile ")));
        assertTrue(engine.challengesSatisfied(List.of(), null));
    }

    @Test
    void isDocumentExpired_handlesFormatsSafely() {
        assertTrue(engine.isDocumentExpired("01/01/2020"));
        assertFalse(engine.isDocumentExpired("01/01/2035"));
        assertFalse(engine.isDocumentExpired(null));
        assertFalse(engine.isDocumentExpired(""));
    }

    private static LivenessResult liveOk() {
        return new LivenessResult(
                true, 1, false, true, 0.94, 0.60,
                true, "", "", true, "", "",
                true, "", 15, List.of(), Map.of());
    }

    private static FaceMatchResult matchOk(double sim) {
        return new FaceMatchResult(
                sim >= 0.42, sim, 0.42, "ok",
                true, true, false, List.of(), List.of(), List.of(), 15, List.of());
    }

    private static PassiveAuthResult paOk() {
        return new PassiveAuthResult(
                true, PassiveAuthenticationPort.Status.VERIFIED, null, "OK",
                "DSC", "CSCA", List.of("DG1", "DG2"), Map.of());
    }

    private static CameraAttestationResult camOk() {
        return new CameraAttestationResult(
                true, CameraAttestationPort.Status.VERIFIED, null, "OK", null, Map.of());
    }
}
