package com.fintech.identity.dto;

import lombok.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CustomerDetailResponse {

    private String userId;
    private String phoneNumber;
    private String fullName;
    private String email;
    private String role;
    private String status;
    private String kycTier;
    private String avatarUrl;
    private LocalDate dateOfBirth;
    private String address;
    private String gender;
    private String identityCardNumber;
    private LocalDate identityCardIssuedDate;
    private String identityCardIssuedPlace;
    private String walletId;
    private String accountNumber;
    private BigDecimal balance;
    private BigDecimal overdraftLimit;
    private String branchName;
    private Instant createdAt;
    private Instant updatedAt;
}
