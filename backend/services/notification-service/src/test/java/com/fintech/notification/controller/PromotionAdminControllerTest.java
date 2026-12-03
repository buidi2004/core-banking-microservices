package com.fintech.notification.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.notification.dto.BannerCampaignRequest;
import com.fintech.notification.dto.BannerMediaResponse;
import com.fintech.notification.dto.BannerPresetsResponse;
import com.fintech.notification.dto.BannerReorderRequest;
import com.fintech.notification.dto.BannerStatusRequest;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.service.BannerMediaService;
import com.fintech.notification.service.PromotionAdminService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = PromotionAdminController.class)
@AutoConfigureMockMvc(addFilters = false)
class PromotionAdminControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private PromotionAdminService promotionAdminService;

    @MockBean
    private BannerMediaService bannerMediaService;

    private Promotion samplePromotion(UUID id) {
        Promotion p = new Promotion();
        p.setId(id);
        p.setName("Giới Thiệu Bạn Bè — Nhận 100K");
        p.setDescription("Mời bạn bè mở ví");
        p.setType("REFERRAL");
        p.setCategory("referral");
        p.setPlacement("ALL");
        p.setDisplayOrder(2);
        p.setBadgeText("MỜI BẠN NHẬN QUÀ");
        p.setHighlightText("TỪ SEN HỒNG BANK");
        p.setButtonText("Mời bạn bè");
        p.setTargetRoute("/referral");
        p.setImageUrl("assets/images/banners/vietnam_halong_bay.jpg");
        p.setRewardAmount(100_000L);
        p.setStartDate(Instant.now());
        p.setEndDate(Instant.now().plus(30, ChronoUnit.DAYS));
        p.setActive(true);
        p.setRulesJson("{\"category\":\"referral\",\"route\":\"/referral\"}");
        return p;
    }

    private BannerCampaignRequest validRequest() {
        BannerCampaignRequest req = new BannerCampaignRequest();
        req.setName("Banner Tết 2027");
        req.setDescription("Ưu đãi chuyển tiền đầu xuân");
        req.setCategory("p2p");
        req.setPlacement("HOME_CAROUSEL");
        req.setBadgeText("LÌ XÌ 2027");
        req.setButtonText("Khám phá");
        req.setTargetRoute("/transfer");
        req.setRewardAmount(50_000L);
        req.setStartDate(Instant.now());
        req.setEndDate(Instant.now().plus(15, ChronoUnit.DAYS));
        req.setActive(true);
        return req;
    }

    @Test
    @DisplayName("GET /api/v1/promotions/admin/campaigns - Cho phép TELLER xem danh sách")
    void listCampaigns_tellerAllowed() throws Exception {
        UUID id = UUID.randomUUID();
        when(promotionAdminService.listCampaigns("NON_DELETED", null, null))
                .thenReturn(List.of(samplePromotion(id)));

        mockMvc.perform(get("/api/v1/promotions/admin/campaigns")
                        .header("X-User-Id", "teller-1")
                        .header("X-User-Role", "ROLE_TELLER"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data[0].badgeText").value("MỜI BẠN NHẬN QUÀ"));
    }

    @Test
    @DisplayName("GET /api/v1/promotions/admin/campaigns - Chặn ROLE_USER và thiếu X-User-Id")
    void listCampaigns_forbiddenAndUnauthorized() throws Exception {
        mockMvc.perform(get("/api/v1/promotions/admin/campaigns")
                        .header("X-User-Role", "ROLE_MANAGER"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/v1/promotions/admin/campaigns")
                        .header("X-User-Id", "user-1")
                        .header("X-User-Role", "ROLE_USER"))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("POST /api/v1/promotions/admin/campaigns - TELLER bị 403, MANAGER tạo thành công 201")
    void createCampaign_rbacAndSuccess() throws Exception {
        BannerCampaignRequest req = validRequest();
        UUID id = UUID.randomUUID();
        when(promotionAdminService.createCampaign(any(), eq("mgr-1")))
                .thenReturn(samplePromotion(id));

        mockMvc.perform(post("/api/v1/promotions/admin/campaigns")
                        .header("X-User-Id", "teller-1")
                        .header("X-User-Role", "ROLE_TELLER")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isForbidden());

        mockMvc.perform(post("/api/v1/promotions/admin/campaigns")
                        .header("X-User-Id", "mgr-1")
                        .header("X-User-Role", "ROLE_MANAGER")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.id").value(id.toString()));
    }

    @Test
    @DisplayName("PUT, PATCH status/reorder, DELETE, POST restore - Hoạt động đầy đủ với ROLE_ADMIN")
    void fullCrudLifecycle_adminSuccess() throws Exception {
        UUID id = UUID.randomUUID();
        Promotion promo = samplePromotion(id);

        when(promotionAdminService.updateCampaign(eq(id), any(), eq("admin-1"))).thenReturn(promo);
        when(promotionAdminService.toggleStatus(id, false, "admin-1")).thenReturn(promo);
        when(promotionAdminService.reorderCampaigns(any(), eq("admin-1"))).thenReturn(List.of(promo));
        when(promotionAdminService.softDeleteCampaign(id, "admin-1")).thenReturn(promo);
        when(promotionAdminService.restoreCampaign(id, "admin-1")).thenReturn(promo);

        mockMvc.perform(put("/api/v1/promotions/admin/campaigns/{id}", id)
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Role", "ROLE_ADMIN")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(validRequest())))
                .andExpect(status().isOk());

        mockMvc.perform(patch("/api/v1/promotions/admin/campaigns/{id}/status", id)
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Role", "ROLE_ADMIN")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(new BannerStatusRequest(false))))
                .andExpect(status().isOk());

        BannerReorderRequest reorderReq = new BannerReorderRequest();
        BannerReorderRequest.BannerOrderItem item = new BannerReorderRequest.BannerOrderItem();
        item.setId(id);
        item.setDisplayOrder(1);
        reorderReq.setItems(List.of(item));

        mockMvc.perform(patch("/api/v1/promotions/admin/campaigns/reorder")
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Role", "ROLE_ADMIN")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(reorderReq)))
                .andExpect(status().isOk());

        mockMvc.perform(delete("/api/v1/promotions/admin/campaigns/{id}", id)
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Role", "ROLE_ADMIN"))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/v1/promotions/admin/campaigns/{id}/restore", id)
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Role", "ROLE_ADMIN"))
                .andExpect(status().isOk());
    }

    @Test
    @DisplayName("POST /api/v1/promotions/admin/media & GET /banner-presets")
    void mediaUploadAndPresets() throws Exception {
        UUID mediaId = UUID.randomUUID();
        MockMultipartFile file = new MockMultipartFile(
                "file", "banner.png", "image/png", new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A});
        when(bannerMediaService.store(any(), eq("mgr-1")))
                .thenReturn(new BannerMediaResponse(mediaId, "/promotions/media/" + mediaId, "banner.png", "image/png", 8, "abc", Instant.now()));
        when(promotionAdminService.getPresetsAndRoutes())
                .thenReturn(new BannerPresetsResponse(List.of(), List.of(), List.of(), List.of()));

        mockMvc.perform(multipart("/api/v1/promotions/admin/media")
                        .file(file)
                        .header("X-User-Id", "mgr-1")
                        .header("X-User-Role", "ROLE_MANAGER"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.data.url").value("/promotions/media/" + mediaId));

        mockMvc.perform(get("/api/v1/promotions/admin/banner-presets")
                        .header("X-User-Id", "teller-1")
                        .header("X-User-Role", "ROLE_TELLER"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true));
    }
}
