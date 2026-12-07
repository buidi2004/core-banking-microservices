package com.fintech.ekyc.grpc;

import java.util.List;
import java.util.Map;

public interface AiInferencePort {

    record ImageSource(byte[] rawBytes, String presignedUrl, String sha256, String mimeType) {
        public static ImageSource fromBytes(byte[] bytes) {
            return new ImageSource(bytes, null, null, "image/jpeg");
        }

        public static ImageSource fromPresignedUrl(String url, String sha256) {
            return new ImageSource(null, url, sha256, "image/jpeg");
        }
    }

    record ModelVersionMeta(
            String capability,
            String modelName,
            String modelVersion,
            String modelSha256,
            String executionProvider
    ) {}

    record LivenessResult(
            boolean faceDetected,
            int faceCount,
            boolean hasCompetingFace,
            boolean isLive,
            double livenessScore,
            double threshold,
            boolean padLevel2Passed,
            String padErrorCode,
            String padErrorMessage,
            boolean qualityPassed,
            String qualityErrorCode,
            String qualityErrorMessage,
            boolean activeChallengesPassed,
            String challengeErrorMessage,
            int latencyMs,
            List<ModelVersionMeta> modelVersions,
            Map<String, String> diagnostics
    ) {}

    record AuxFrameMatch(int frameIndex, boolean faceDetected, boolean matched, double similarity, String reason) {}

    record FaceMatchResult(
            boolean matched,
            Double similarity,
            double threshold,
            String reason,
            boolean selfieFaceDetected,
            boolean referenceFaceDetected,
            boolean hasCompetingFace,
            List<AuxFrameMatch> auxFrames,
            List<Double> selfieEmbedding,
            List<Double> fusedEmbedding,
            int latencyMs,
            List<ModelVersionMeta> modelVersions
    ) {}

    record OcrResult(
            boolean success,
            String documentNumber,
            String fullName,
            String dateOfBirth,
            String gender,
            String nationality,
            String placeOfOrigin,
            String placeOfResidence,
            String expiryDate,
            String issueDate,
            String issuingAuthority,
            List<String> mrzLines,
            double confidence,
            String errorCode,
            String errorMessage,
            int latencyMs,
            List<ModelVersionMeta> modelVersions
    ) {}

    record HealthStatus(
            String serviceName,
            String status,
            String executionProvider,
            List<ModelVersionMeta> loadedModels
    ) {}

    LivenessResult checkLiveness(
            String requestId,
            ImageSource selfie,
            List<ImageSource> auxFrames,
            List<String> issuedChallenges,
            boolean checkQuality
    );

    FaceMatchResult matchFaceWithReferenceImage(
            String requestId,
            ImageSource selfie,
            ImageSource referenceImage,
            List<ImageSource> auxFrames,
            boolean returnFusedEmbedding
    );

    default FaceMatchResult matchFaceWithReferenceImage(
            String requestId,
            ImageSource selfie,
            ImageSource referenceImage,
            List<ImageSource> auxFrames,
            List<ImageSource> burstFrames,
            boolean returnFusedEmbedding) {
        return matchFaceWithReferenceImage(requestId, selfie, referenceImage, auxFrames, returnFusedEmbedding);
    }

    FaceMatchResult matchFaceWithEmbedding(
            String requestId,
            ImageSource selfie,
            List<Double> referenceEmbedding,
            List<ImageSource> auxFrames
    );

    default FaceMatchResult matchFaceWithEmbedding(
            String requestId,
            ImageSource selfie,
            List<Double> referenceEmbedding,
            List<ImageSource> auxFrames,
            List<ImageSource> burstFrames) {
        return matchFaceWithEmbedding(requestId, selfie, referenceEmbedding, auxFrames);
    }

    OcrResult ocrDocument(
            String requestId,
            ImageSource frontImage,
            ImageSource backImage,
            String documentType
    );

    HealthStatus health();
}
