package com.fintech.ekyc.dto;

import com.fintech.ekyc.grpc.AiInferencePort;
import lombok.*;

import java.util.List;
import java.util.Map;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class VerifyResultResponse {
    private String sessionId;
    private Map<String, Object> liveness;
    private Map<String, Object> faceMatch;
    private String decision;
    private int latencyMs;
    private String errorCode;
    private String errorMessage;
    private String retryStep;
    private String biometricProof;
    private List<AiInferencePort.ModelVersionMeta> modelVersions;
}
