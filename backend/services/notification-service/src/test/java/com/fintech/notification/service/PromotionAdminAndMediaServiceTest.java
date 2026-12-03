package com.fintech.notification.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.notification.audit.AuditEventPublisher;
import com.fintech.notification.dto.BannerCampaignRequest;
import com.fintech.notification.entity.BannerMedia;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.notification.WebSocketNotifier;
import com.fintech.notification.repository.BannerMediaRepository;
import com.fintech.notification.repository.PromotionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.mock.web.MockMultipartFile;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PromotionAdminAndMediaServiceTest {

    @Mock
    private PromotionRepository promotionRepository;
    @Mock
    private BannerMediaRepository bannerMediaRepository;
    @Mock
    private AuditEventPublisher auditEventPublisher;
    @Mock
    private WebSocketNotifier webSocketNotifier;

    private PromotionAdminService adminService;
    private BannerMediaService mediaService;

    @BeforeEach
    void setUp() {
        adminService = new PromotionAdminService(
                promotionRepository, new ObjectMapper(), auditEventPublisher, webSocketNotifier);
        mediaService = new BannerMediaService(bannerMediaRepository);
    }

    private BannerCampaignRequest validRequest() {
        BannerCampaignRequest req = new BannerCampaignRequest();
        req.setName("Giới Thiệu Bạn Bè — Nhận 100K");
        req.setDescription("Mời bạn bè mở ví");
        req.setCategory("referral");
        req.setPlacement("HOME_CAROUSEL");
        req.setBadgeText("MỜI BẠN NHẬN QUÀ");
        req.setButtonText("Mời bạn bè");
        req.setTargetRoute("/referral");
        req.setImageUrl("assets/images/banners/vietnam_halong_bay.jpg");
        req.setRewardAmount(100_000L);
        req.setStartDate(Instant.now());
        req.setEndDate(Instant.now().plus(30, ChronoUnit.DAYS));
        req.setActive(true);
        return req;
    }

    @Test
    @DisplayName("createCampaign đồng bộ rulesJson hợp lệ và chịu lỗi Kafka/WebSocket")
    void createCampaign_syncsRulesJsonAndResilientToKafkaOutage() {
        when(promotionRepository.findByDeletedFalseOrderByDisplayOrderAscCreatedAtDesc())
                .thenReturn(List.of());
        when(promotionRepository.save(any(Promotion.class))).thenAnswer(inv -> {
            Promotion p = inv.getArgument(0);
            p.setId(UUID.randomUUID());
            return p;
        });
        doThrow(new RuntimeException("Kafka down")).when(auditEventPublisher).publish(any());

        Promotion saved = adminService.createCampaign(validRequest(), "mgr-1");

        assertThat(saved.getDisplayOrder()).isEqualTo(1);
        assertThat(saved.getOverlayOpacity()).isEqualTo(0);
        assertThat(saved.getTextTone()).isEqualTo("AUTO");
        assertThat(saved.getRulesJson()).contains("\"route\":\"/referral\"");
        assertThat(saved.getRulesJson()).contains("\"badge\":\"MỜI BẠN NHẬN QUÀ\"");
        assertThat(saved.getRulesJson()).contains("\"overlayOpacity\":0");
        verify(webSocketNotifier).pushPromotionsUpdated("CREATED", saved.getId().toString());
    }

    @Test
    @DisplayName("createCampaign cho phép chỉ up ảnh + route mà không cần nhập chữ banner")
    void createCampaign_allowsImageOnlyPayloadWithoutManualText() {
        when(promotionRepository.findByDeletedFalseOrderByDisplayOrderAscCreatedAtDesc())
                .thenReturn(List.of());
        when(promotionRepository.save(any(Promotion.class))).thenAnswer(inv -> {
            Promotion p = inv.getArgument(0);
            p.setId(UUID.randomUUID());
            return p;
        });

        BannerCampaignRequest req = new BannerCampaignRequest();
        req.setImageUrl("/promotions/media/11111111-1111-1111-1111-111111111111");
        req.setTargetRoute("/deposit");
        req.setStartDate(Instant.now());
        req.setEndDate(Instant.now().plus(30, ChronoUnit.DAYS));

        Promotion saved = adminService.createCampaign(req, "mgr-1");

        assertThat(saved.getName()).isEqualTo("Banner /deposit");
        assertThat(saved.getImageUrl()).isEqualTo("/promotions/media/11111111-1111-1111-1111-111111111111");
        assertThat(saved.getOverlayOpacity()).isEqualTo(0);
        assertThat(saved.getTargetRoute()).isEqualTo("/deposit");
    }

    @Test
    @DisplayName("Validate chặn endDate <= startDate, route độc hại, ảnh SVG XSS, và overlay hex/opacity sai")
    void validationRejectsInvalidInputs() {
        BannerCampaignRequest badDates = validRequest();
        badDates.setEndDate(badDates.getStartDate().minus(1, ChronoUnit.HOURS));
        assertThatThrownBy(() -> adminService.createCampaign(badDates, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Ngày kết thúc");

        BannerCampaignRequest badRoute = validRequest();
        badRoute.setTargetRoute("javascript:alert(1)");
        assertThatThrownBy(() -> adminService.createCampaign(badRoute, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);

        BannerCampaignRequest svgImg = validRequest();
        svgImg.setImageUrl("data:image/svg+xml,<svg/>");
        assertThatThrownBy(() -> adminService.createCampaign(svgImg, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);

        BannerCampaignRequest badHex = validRequest();
        badHex.setOverlayColor("red");
        assertThatThrownBy(() -> adminService.createCampaign(badHex, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);

        BannerCampaignRequest badOpacity = validRequest();
        badOpacity.setOverlayOpacity(99);
        assertThatThrownBy(() -> adminService.createCampaign(badOpacity, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("softDelete đánh dấu isDeleted=true, active=false và toggle từ chối nếu đã xóa")
    void softDeleteAndToggleGuard() {
        UUID id = UUID.randomUUID();
        Promotion existing = new Promotion();
        existing.setId(id);
        existing.setName("Banner cũ");
        existing.setActive(true);
        existing.setDeleted(false);
        when(promotionRepository.findById(id)).thenReturn(Optional.of(existing));
        when(promotionRepository.save(any(Promotion.class))).thenAnswer(inv -> inv.getArgument(0));

        Promotion deleted = adminService.softDeleteCampaign(id, "mgr-1");
        assertThat(deleted.isDeleted()).isTrue();
        assertThat(deleted.isActive()).isFalse();
        assertThat(deleted.getDeletedAt()).isNotNull();

        assertThatThrownBy(() -> adminService.toggleStatus(id, true, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("BannerMediaService nhận PNG/JPEG/WEBP magic bytes và chặn SVG")
    void bannerMediaMagicBytesValidation() {
        byte[] pngBytes = new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00};
        MockMultipartFile pngFile = new MockMultipartFile("file", "../evil/banner.png", "image/png", pngBytes);
        when(bannerMediaRepository.save(any(BannerMedia.class))).thenAnswer(inv -> {
            BannerMedia m = inv.getArgument(0);
            m.setId(UUID.randomUUID());
            return m;
        });

        var res = mediaService.store(pngFile, "mgr-1");
        assertThat(res.contentType()).isEqualTo("image/png");
        assertThat(res.fileName()).isEqualTo("banner.png");
        assertThat(res.url()).startsWith("/promotions/media/");

        MockMultipartFile svgFakePng = new MockMultipartFile(
                "file", "hack.png", "image/png", "<svg onload=alert(1)>".getBytes(StandardCharsets.UTF_8));
        assertThatThrownBy(() -> mediaService.store(svgFakePng, "mgr-1"))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
