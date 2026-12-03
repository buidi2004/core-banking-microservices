package com.fintech.notification.controller;

import com.fintech.notification.entity.BannerMedia;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.service.BannerMediaService;
import com.fintech.notification.service.PromotionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.NoSuchElementException;
import java.util.UUID;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = PromotionController.class)
@AutoConfigureMockMvc(addFilters = false)
class PromotionControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private PromotionService promotionService;

    @MockBean
    private BannerMediaService bannerMediaService;

    @Test
    @DisplayName("GET /api/v1/promotions/campaigns - Hỗ trợ filter placement")
    void getActiveCampaigns_success() throws Exception {
        Promotion p = new Promotion();
        p.setId(UUID.randomUUID());
        p.setName("Giới Thiệu Bạn Bè — Nhận 100K");
        p.setType("REFERRAL");
        p.setPlacement("HOME_CAROUSEL");
        when(promotionService.getActiveCampaigns("HOME_CAROUSEL")).thenReturn(List.of(p));

        mockMvc.perform(get("/api/v1/promotions/campaigns").param("placement", "HOME_CAROUSEL"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data[0].name").value("Giới Thiệu Bạn Bè — Nhận 100K"));
    }

    @Test
    @DisplayName("GET /api/v1/promotions/media/{id} - Trả binary ảnh với ETag, hỗ trợ 304 và 404")
    void getBannerMedia_servesAndValidates() throws Exception {
        UUID id = UUID.randomUUID();
        byte[] png = new byte[]{(byte) 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A};
        BannerMedia media = new BannerMedia();
        media.setId(id);
        media.setContentType("image/png");
        media.setByteSize((long) png.length);
        media.setSha256("deadbeef");
        media.setData(png);

        when(bannerMediaService.getMedia(id)).thenReturn(media);

        mockMvc.perform(get("/api/v1/promotions/media/{id}", id))
                .andExpect(status().isOk())
                .andExpect(header().string("ETag", "\"deadbeef\""))
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(content().contentType("image/png"))
                .andExpect(content().bytes(png));

        mockMvc.perform(get("/api/v1/promotions/media/{id}", id)
                        .header("If-None-Match", "\"deadbeef\""))
                .andExpect(status().isNotModified());

        UUID missingId = UUID.randomUUID();
        when(bannerMediaService.getMedia(missingId)).thenThrow(new NoSuchElementException("Not found"));
        mockMvc.perform(get("/api/v1/promotions/media/{id}", missingId))
                .andExpect(status().isNotFound());

        mockMvc.perform(get("/api/v1/promotions/media/not-a-uuid"))
                .andExpect(status().isBadRequest());
    }
}
