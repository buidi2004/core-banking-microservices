package com.fintech.identity.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.repository.UserKycRepository;
import com.fintech.identity.repository.UserProfileRepository;
import com.fintech.identity.repository.UserRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(
        controllers = InternalUserController.class,
        properties = "ekyc.internal.api.key=0123456789abcdef0123456789abcdef"
)
@AutoConfigureMockMvc(addFilters = false)
class InternalUserControllerSyncTest {

    private static final String INTERNAL_KEY = "0123456789abcdef0123456789abcdef";

    @Autowired
    private MockMvc mockMvc;
    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private UserRepository userRepository;
    @MockBean
    private UserProfileRepository userProfileRepository;
    @MockBean
    private UserKycRepository userKycRepository;

    @Test
    @DisplayName("POST /api/v1/internal/users/{id}/kyc-sync: Yêu cầu X-Internal-Key và đồng bộ kycTier + profile")
    void syncKycOutcome_AuthSuccessAndConflict() throws Exception {
        mockMvc.perform(post("/api/v1/internal/users/user-1/kyc-sync")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"kycTier\":\"VERIFIED\"}"))
                .andExpect(status().isUnauthorized());

        UserEntity user = UserEntity.builder()
                .id("user-1")
                .phoneNumber("0901234567")
                .kycTier("UNVERIFIED")
                .status("ACTIVE")
                .build();
        when(userRepository.findById("user-1")).thenReturn(Optional.of(user));
        when(userProfileRepository.findByIdentityCardNumber("079095001234")).thenReturn(Optional.empty());
        when(userProfileRepository.findByUserId("user-1")).thenReturn(Optional.empty());
        when(userRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(userProfileRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        mockMvc.perform(post("/api/v1/internal/users/user-1/kyc-sync")
                        .header("X-Internal-Key", INTERNAL_KEY)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "kycTier", "VERIFIED",
                                "documentNumber", "079095001234",
                                "nfcData", Map.of("fullName", "NGUYEN VAN A", "gender", "Nam")
                        ))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.kycTier").value("VERIFIED"))
                .andExpect(jsonPath("$.fullName").value("NGUYEN VAN A"));
        verify(userProfileRepository).save(any(UserProfileEntity.class));

        when(userProfileRepository.findByIdentityCardNumber("079095009999"))
                .thenReturn(Optional.of(UserProfileEntity.builder().id("p2").userId("other-user").build()));

        mockMvc.perform(post("/api/v1/internal/users/user-1/kyc-sync")
                        .header("X-Internal-Key", INTERNAL_KEY)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of(
                                "kycTier", "VERIFIED",
                                "documentNumber", "079095009999"
                        ))))
                .andExpect(status().isConflict());
    }
}
