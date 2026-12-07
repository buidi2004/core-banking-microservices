package com.fintech.ekyc.grpc;

import com.fintech.contracts.ekyc.v1.CheckLivenessRequest;
import com.fintech.contracts.ekyc.v1.CheckLivenessResponse;
import com.fintech.contracts.ekyc.v1.EkycInferenceServiceGrpc;
import com.fintech.contracts.ekyc.v1.HealthRequest;
import com.fintech.contracts.ekyc.v1.HealthResponse;
import com.fintech.contracts.ekyc.v1.ImageInput;
import com.fintech.contracts.ekyc.v1.MatchFaceRequest;
import com.fintech.contracts.ekyc.v1.MatchFaceResponse;
import com.fintech.contracts.ekyc.v1.ModelVersionInfo;
import com.fintech.contracts.ekyc.v1.OcrDocumentRequest;
import com.fintech.contracts.ekyc.v1.OcrDocumentResponse;
import com.fintech.ekyc.config.EkycProperties;
import com.google.protobuf.ByteString;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import io.grpc.Metadata;
import io.grpc.Status;
import io.grpc.StatusRuntimeException;
import io.grpc.stub.MetadataUtils;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import net.devh.boot.grpc.client.inject.GrpcClient;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.concurrent.TimeUnit;

/**
 * gRPC Client gọi stateless ai-inference-service với Timeout, Retry (chỉ lỗi mạng tạm thời)
 * và Circuit Breaker fail-closed.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class AiInferenceGrpcClient implements AiInferencePort {

    private static final Metadata.Key<String> INTERNAL_TOKEN_HEADER =
            Metadata.Key.of("x-internal-service-token", Metadata.ASCII_STRING_MARSHALLER);

    private final EkycProperties properties;

    @GrpcClient("ai-inference-service")
    private EkycInferenceServiceGrpc.EkycInferenceServiceBlockingStub inferenceStub;

    public void setInferenceStub(EkycInferenceServiceGrpc.EkycInferenceServiceBlockingStub stub) {
        this.inferenceStub = stub;
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public LivenessResult checkLiveness(
            String requestId,
            ImageSource selfie,
            List<ImageSource> auxFrames,
            List<String> issuedChallenges,
            boolean checkQuality) {
        try {
            CheckLivenessRequest.Builder req = CheckLivenessRequest.newBuilder()
                    .setRequestId(nonNull(requestId))
                    .setSelfie(toProtoImage(selfie))
                    .setCheckQuality(checkQuality);
            if (auxFrames != null) {
                auxFrames.forEach(f -> req.addAuxFrames(toProtoImage(f)));
            }
            if (issuedChallenges != null) {
                req.addAllIssuedChallenges(issuedChallenges);
            }

            CheckLivenessResponse resp = configuredStub().checkLiveness(req.build());
            return new LivenessResult(
                    resp.getFaceDetected(),
                    resp.getFaceCount(),
                    resp.getHasCompetingFace(),
                    resp.getIsLive(),
                    resp.getLivenessScore(),
                    resp.getThreshold(),
                    resp.getPadLevel2Passed(),
                    resp.getPadErrorCode(),
                    resp.getPadErrorMessage(),
                    resp.getQualityPassed(),
                    resp.getQualityErrorCode(),
                    resp.getQualityErrorMessage(),
                    resp.getActiveChallengesPassed(),
                    resp.getChallengeErrorMessage(),
                    resp.getLatencyMs(),
                    mapModels(resp.getModelVersionsList()),
                    resp.getDiagnosticsMap()
            );
        } catch (StatusRuntimeException e) {
            throw translateGrpcException("CheckLiveness", requestId, e);
        }
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public FaceMatchResult matchFaceWithReferenceImage(
            String requestId,
            ImageSource selfie,
            ImageSource referenceImage,
            List<ImageSource> auxFrames,
            boolean returnFusedEmbedding) {
        return matchFaceWithReferenceImage(requestId, selfie, referenceImage, auxFrames, List.of(), returnFusedEmbedding);
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public FaceMatchResult matchFaceWithReferenceImage(
            String requestId,
            ImageSource selfie,
            ImageSource referenceImage,
            List<ImageSource> auxFrames,
            List<ImageSource> burstFrames,
            boolean returnFusedEmbedding) {
        try {
            MatchFaceRequest.Builder req = MatchFaceRequest.newBuilder()
                    .setRequestId(nonNull(requestId))
                    .setSelfie(toProtoImage(selfie))
                    .setReferenceImage(toProtoImage(referenceImage))
                    .setReturnFusedEmbedding(returnFusedEmbedding);
            if (auxFrames != null) {
                auxFrames.forEach(f -> req.addAuxFrames(toProtoImage(f)));
            }
            if (burstFrames != null) {
                burstFrames.forEach(f -> req.addBurstFrames(toProtoImage(f)));
            }
            MatchFaceResponse resp = configuredStub().matchFace(req.build());
            return mapMatchResponse(resp);
        } catch (StatusRuntimeException e) {
            throw translateGrpcException("MatchFace(image)", requestId, e);
        }
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public FaceMatchResult matchFaceWithEmbedding(
            String requestId,
            ImageSource selfie,
            List<Double> referenceEmbedding,
            List<ImageSource> auxFrames) {
        return matchFaceWithEmbedding(requestId, selfie, referenceEmbedding, auxFrames, List.of());
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public FaceMatchResult matchFaceWithEmbedding(
            String requestId,
            ImageSource selfie,
            List<Double> referenceEmbedding,
            List<ImageSource> auxFrames,
            List<ImageSource> burstFrames) {
        try {
            MatchFaceRequest.Builder req = MatchFaceRequest.newBuilder()
                    .setRequestId(nonNull(requestId))
                    .setSelfie(toProtoImage(selfie));
            if (referenceEmbedding != null) {
                referenceEmbedding.forEach(d -> req.addReferenceEmbedding(d.floatValue()));
            }
            if (auxFrames != null) {
                auxFrames.forEach(f -> req.addAuxFrames(toProtoImage(f)));
            }
            if (burstFrames != null) {
                burstFrames.forEach(f -> req.addBurstFrames(toProtoImage(f)));
            }
            MatchFaceResponse resp = configuredStub().matchFace(req.build());
            return mapMatchResponse(resp);
        } catch (StatusRuntimeException e) {
            throw translateGrpcException("MatchFace(embedding)", requestId, e);
        }
    }

    @Override
    @CircuitBreaker(name = "aiInferenceCb")
    @Retry(name = "aiInferenceRetry")
    public OcrResult ocrDocument(
            String requestId,
            ImageSource frontImage,
            ImageSource backImage,
            String documentType) {
        try {
            OcrDocumentRequest.Builder req = OcrDocumentRequest.newBuilder()
                    .setRequestId(nonNull(requestId))
                    .setDocumentType(documentType != null ? documentType : "CCCD_VN");
            if (frontImage != null) {
                req.setFrontImage(toProtoImage(frontImage));
            }
            if (backImage != null) {
                req.setBackImage(toProtoImage(backImage));
            }
            OcrDocumentResponse resp = configuredStub().ocrDocument(req.build());
            return new OcrResult(
                    resp.getSuccess(),
                    resp.getDocumentNumber(),
                    resp.getFullName(),
                    resp.getDateOfBirth(),
                    resp.getGender(),
                    resp.getNationality(),
                    resp.getPlaceOfOrigin(),
                    resp.getPlaceOfResidence(),
                    resp.getExpiryDate(),
                    resp.getIssueDate(),
                    resp.getIssuingAuthority(),
                    resp.getMrzLinesList(),
                    resp.getConfidence(),
                    resp.getErrorCode(),
                    resp.getErrorMessage(),
                    resp.getLatencyMs(),
                    mapModels(resp.getModelVersionsList())
            );
        } catch (StatusRuntimeException e) {
            throw translateGrpcException("OcrDocument", requestId, e);
        }
    }

    @Override
    public HealthStatus health() {
        try {
            HealthResponse resp = configuredStub().health(HealthRequest.getDefaultInstance());
            return new HealthStatus(
                    resp.getServiceName(),
                    resp.getStatus(),
                    resp.getExecutionProvider(),
                    mapModels(resp.getLoadedModelsList())
            );
        } catch (Exception e) {
            return new HealthStatus("ai-inference-service", "DOWN", "UNKNOWN", List.of());
        }
    }

    private EkycInferenceServiceGrpc.EkycInferenceServiceBlockingStub configuredStub() {
        if (inferenceStub == null) {
            throw new AiTransientException("ai-inference-service gRPC stub chưa sẵn sàng");
        }
        var stub = inferenceStub.withDeadlineAfter(properties.getAiGrpcTimeoutMs(), TimeUnit.MILLISECONDS);
        String token = properties.getAiInternalToken();
        if (token != null && !token.isBlank()) {
            Metadata md = new Metadata();
            md.put(INTERNAL_TOKEN_HEADER, token);
            stub = stub.withInterceptors(MetadataUtils.newAttachHeadersInterceptor(md));
        }
        return stub;
    }

    private RuntimeException translateGrpcException(String op, String requestId, StatusRuntimeException e) {
        Status.Code code = e.getStatus().getCode();
        log.warn("ai-inference-service {} failed req={} status={}: {}", op, requestId, code, e.getStatus().getDescription());
        if (code == Status.Code.INVALID_ARGUMENT || code == Status.Code.FAILED_PRECONDITION) {
            return new AiBadInputException(nonNull(e.getStatus().getDescription()), e);
        }
        return new AiTransientException("Lỗi gọi AI Inference Service (" + code + ")", e);
    }

    private static ImageInput toProtoImage(ImageSource src) {
        ImageInput.Builder builder = ImageInput.newBuilder()
                .setMimeType(src.mimeType() != null ? src.mimeType() : "image/jpeg");
        if (src.sha256() != null) {
            builder.setSha256(src.sha256());
        }
        if (src.rawBytes() != null && src.rawBytes().length > 0) {
            builder.setRawBytes(ByteString.copyFrom(src.rawBytes()));
        } else if (src.presignedUrl() != null && !src.presignedUrl().isBlank()) {
            builder.setPresignedUrl(src.presignedUrl());
        }
        return builder.build();
    }

    private static FaceMatchResult mapMatchResponse(MatchFaceResponse resp) {
        return new FaceMatchResult(
                resp.getMatched(),
                resp.getHasSimilarity() ? resp.getSimilarity() : null,
                resp.getThreshold(),
                resp.getReason(),
                resp.getSelfieFaceDetected(),
                resp.getReferenceFaceDetected(),
                resp.getHasCompetingFace(),
                resp.getAuxFramesList().stream()
                        .map(a -> new AuxFrameMatch(
                                a.getFrameIndex(),
                                a.getFaceDetected(),
                                a.getMatched(),
                                a.getSimilarity(),
                                a.getReason()))
                        .toList(),
                resp.getSelfieEmbeddingList().stream().map(Float::doubleValue).toList(),
                resp.getFusedEmbeddingList().stream().map(Float::doubleValue).toList(),
                resp.getLatencyMs(),
                mapModels(resp.getModelVersionsList())
        );
    }

    private static List<ModelVersionMeta> mapModels(List<ModelVersionInfo> list) {
        return list.stream()
                .map(m -> new ModelVersionMeta(
                        m.getCapability(),
                        m.getModelName(),
                        m.getModelVersion(),
                        m.getModelSha256(),
                        m.getExecutionProvider()))
                .toList();
    }

    private static String nonNull(String s) {
        return s != null ? s : "";
    }
}
