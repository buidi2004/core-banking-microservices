package com.fintech.ekyc.service;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.TemplateCryptoService;
import com.fintech.ekyc.domain.entity.BiometricTemplateGalleryEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateGalleryRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * Quản lý gallery đa template (mã hóa AES-GCM) & phát hiện trùng khuôn mặt 1:N chống mở nhiều tài khoản.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class FaceDeduplicationService {

    public record DuplicateMatch(
            String matchedUserId,
            double similarity,
            String galleryId
    ) {}

    private final BiometricTemplateGalleryRepository galleryRepository;
    private final TemplateCryptoService templateCryptoService;
    private final EkycProperties properties;

    @Transactional
    public void enrollTemplate(
            String userId,
            String templateKind,
            List<Double> embedding,
            double qualityScore,
            String modelName,
            String modelVersion,
            String modelSha256,
            String sessionId) {
        if (userId == null || userId.isBlank() || embedding == null || embedding.isEmpty()) {
            return;
        }
        if (modelVersion == null || modelVersion.isBlank()) {
            return;
        }
        String encrypted = templateCryptoService.encryptEmbedding(embedding);
        galleryRepository.save(BiometricTemplateGalleryEntity.builder()
                .id(UUID.randomUUID().toString())
                .userId(userId)
                .templateKind(templateKind != null ? templateKind : "ONBOARDING_SELFIE")
                .embeddingEncrypted(encrypted)
                .qualityScore(qualityScore)
                .modelName(modelName != null ? modelName : "w600k_r50.onnx")
                .modelVersion(modelVersion)
                .modelSha256(modelSha256)
                .sourceSessionId(sessionId)
                .active(true)
                .build());

        int maxPerUser = Math.max(1, properties.getMaxGalleryTemplatesPerUser());
        List<BiometricTemplateGalleryEntity> active =
                galleryRepository.findByUserIdAndActiveTrueOrderByCreatedAtDesc(userId);
        if (active.size() > maxPerUser) {
            for (int i = maxPerUser; i < active.size(); i++) {
                active.get(i).setActive(false);
                galleryRepository.save(active.get(i));
            }
        }
    }

    @Transactional(readOnly = true)
    public Optional<DuplicateMatch> findDuplicate(
            String userId,
            List<Double> candidateEmbedding,
            String modelVersion) {
        if (userId == null || userId.isBlank()
                || candidateEmbedding == null || candidateEmbedding.isEmpty()
                || modelVersion == null || modelVersion.isBlank()) {
            return Optional.empty();
        }
        List<BiometricTemplateGalleryEntity> peers =
                galleryRepository.findByModelVersionAndActiveTrueAndUserIdNot(modelVersion, userId);
        double threshold = properties.getDedupSimilarityThreshold();

        DuplicateMatch best = null;
        for (BiometricTemplateGalleryEntity peer : peers) {
            try {
                List<Double> peerEmb = templateCryptoService.decryptEmbedding(peer.getEmbeddingEncrypted());
                double sim = cosineSimilarity(candidateEmbedding, peerEmb);
                if (sim >= threshold && (best == null || sim > best.similarity())) {
                    best = new DuplicateMatch(peer.getUserId(), sim, peer.getId());
                }
            } catch (Exception e) {
                log.warn("Không thể giải mã template gallery id={} trong 1:N dedup: {}", peer.getId(), e.getMessage());
            }
        }
        return Optional.ofNullable(best);
    }

    public static double cosineSimilarity(List<Double> a, List<Double> b) {
        if (a == null || b == null || a.size() != b.size() || a.isEmpty()) {
            return 0.0;
        }
        double dot = 0.0;
        double normA = 0.0;
        double normB = 0.0;
        for (int i = 0; i < a.size(); i++) {
            double va = a.get(i);
            double vb = b.get(i);
            dot += va * vb;
            normA += va * va;
            normB += vb * vb;
        }
        double denom = Math.sqrt(normA) * Math.sqrt(normB);
        if (denom <= 1e-9) {
            return 0.0;
        }
        return Math.max(-1.0, Math.min(1.0, dot / denom));
    }
}
