package com.fintech.ekyc.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Getter
@Setter
@ConfigurationProperties(prefix = "ekyc")
public class EkycProperties {

    private boolean requireAuthHeader = false;
    private boolean allowInmemorySessionFallback = false;
    private String internalApiKey = "";
    private String proofSigningKey = "";
    private String rsaPrivateKeyPath = "../ekyc-ai-service/certs/ekyc_private.pem";
    private int sessionTtlSeconds = 900;
    private int biometricProofTtlSeconds = 120;
    private int maxDecryptedBytes = 8 * 1024 * 1024;
    private double faceMatchThreshold = 0.42;
    private double manualReviewThreshold = 0.40;
    private double autoApproveThreshold = 0.52;
    private double transactionFaceMatchThreshold = 0.42;
    private double dedupSimilarityThreshold = 0.68;
    private int maxGalleryTemplatesPerUser = 5;
    private String templateEncryptionKey = "";
    private double livenessThreshold = 0.60;
    private String identityServiceUrl = "http://localhost:8081";
    private long aiGrpcTimeoutMs = 4000;
    private String aiInternalToken = "";
    private Storage storage = new Storage();
    private Webhook webhook = new Webhook();
    private RabbitMq rabbitmq = new RabbitMq();
    private Outbox outbox = new Outbox();
    private Nfc nfc = new Nfc();
    private Camera camera = new Camera();

    @Getter
    @Setter
    public static class Storage {
        private boolean enabled = true;
        private String endpoint = "http://localhost:9000";
        private String bucket = "ekyc-documents";
        private String accessKey = "minioadmin";
        private String secretKey = "MinioSecure#2026!";
        private String region = "us-east-1";
        private int presignedTtlSeconds = 60;
    }

    @Getter
    @Setter
    public static class Webhook {
        private String callbackUrl = "";
        private String signingSecret = "";
    }

    @Getter
    @Setter
    public static class RabbitMq {
        private String exchange = "ekyc.jobs.exchange";
        private String queue = "ekyc.jobs.queue";
        private String dlq = "ekyc.jobs.dlq";
        private String routingKey = "ekyc.job.process";
    }

    @Getter
    @Setter
    public static class Outbox {
        private long pollIntervalMs = 500;
        private int batchSize = 50;
        private int maxRetry = 5;
    }

    @Getter
    @Setter
    public static class Nfc {
        private Csca csca = new Csca();

        @Getter
        @Setter
        public static class Csca {
            private boolean enabled = true;
            private boolean strictMode = false;
            private String trustStorePath = "classpath:certs/csca";
            private boolean checkRevocation = false;
            private boolean verifyChipPhotoMatch = true;
        }
    }

    @Getter
    @Setter
    public static class Camera {
        private Attestation attestation = new Attestation();

        @Getter
        @Setter
        public static class Attestation {
            private boolean enabled = true;
            private boolean strictMode = false;
            private boolean requireFrontLens = true;
            private boolean rejectExternalOrVirtual = true;
            private boolean rejectEmulator = false;
            private int minTimestampSamples = 2;
            private boolean playIntegrityStrict = false;
            private String androidPackageName = "";
            private String playIntegrityDecodeEndpoint = "";
        }
    }
}
