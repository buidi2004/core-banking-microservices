package com.fintech.notification.dto;

import java.time.Instant;
import java.util.UUID;

public record BannerMediaResponse(
        UUID id,
        String url,
        String fileName,
        String contentType,
        long byteSize,
        String sha256,
        Instant createdAt
) {
}
