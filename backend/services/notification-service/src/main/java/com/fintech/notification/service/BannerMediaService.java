package com.fintech.notification.service;

import com.fintech.notification.dto.BannerMediaResponse;
import com.fintech.notification.entity.BannerMedia;
import com.fintech.notification.repository.BannerMediaRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.NoSuchElementException;
import java.util.UUID;

@Service
public class BannerMediaService {

    public static final long MAX_FILE_SIZE_BYTES = 2L * 1024 * 1024;

    private final BannerMediaRepository bannerMediaRepository;

    public BannerMediaService(BannerMediaRepository bannerMediaRepository) {
        this.bannerMediaRepository = bannerMediaRepository;
    }

    @Transactional
    public BannerMediaResponse store(MultipartFile file, String actorId) {
        if (file == null || file.isEmpty()) {
            throw new IllegalArgumentException("Vui lòng chọn file ảnh để tải lên");
        }
        if (file.getSize() > MAX_FILE_SIZE_BYTES) {
            throw new IllegalArgumentException("Kích thước ảnh tối đa 2MB");
        }

        byte[] bytes;
        try {
            bytes = file.getBytes();
        } catch (IOException e) {
            throw new IllegalArgumentException("Không đọc được nội dung file ảnh");
        }

        if (bytes.length == 0 || bytes.length > MAX_FILE_SIZE_BYTES) {
            throw new IllegalArgumentException("Kích thước ảnh không hợp lệ (tối đa 2MB)");
        }

        String detectedContentType = detectImageContentType(bytes);
        String cleanFileName = sanitizeFileName(file.getOriginalFilename());
        String sha256 = sha256Hex(bytes);

        BannerMedia entity = new BannerMedia();
        entity.setFileName(cleanFileName);
        entity.setContentType(detectedContentType);
        entity.setByteSize((long) bytes.length);
        entity.setSha256(sha256);
        entity.setData(bytes);
        entity.setCreatedBy(actorId);

        BannerMedia saved = bannerMediaRepository.save(entity);
        return new BannerMediaResponse(
                saved.getId(),
                "/promotions/media/" + saved.getId(),
                saved.getFileName(),
                saved.getContentType(),
                saved.getByteSize(),
                saved.getSha256(),
                saved.getCreatedAt()
        );
    }

    @Transactional(readOnly = true)
    public BannerMedia getMedia(UUID id) {
        return bannerMediaRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Không tìm thấy ảnh banner: " + id));
    }

    public static String detectImageContentType(byte[] data) {
        if (data.length >= 8
                && (data[0] & 0xFF) == 0x89
                && data[1] == 0x50
                && data[2] == 0x4E
                && data[3] == 0x47
                && data[4] == 0x0D
                && data[5] == 0x0A
                && data[6] == 0x1A
                && data[7] == 0x0A) {
            return "image/png";
        }
        if (data.length >= 3
                && (data[0] & 0xFF) == 0xFF
                && (data[1] & 0xFF) == 0xD8
                && (data[2] & 0xFF) == 0xFF) {
            return "image/jpeg";
        }
        if (data.length >= 12) {
            String riff = new String(data, 0, 4, StandardCharsets.US_ASCII);
            String webp = new String(data, 8, 4, StandardCharsets.US_ASCII);
            if ("RIFF".equals(riff) && "WEBP".equals(webp)) {
                return "image/webp";
            }
        }
        throw new IllegalArgumentException("Chỉ hỗ trợ ảnh định dạng PNG, JPEG hoặc WEBP hợp lệ");
    }

    private static String sanitizeFileName(String original) {
        if (original == null || original.isBlank()) {
            return "banner-image";
        }
        String base = original.replace("\\", "/");
        int slashIdx = base.lastIndexOf('/');
        if (slashIdx >= 0) {
            base = base.substring(slashIdx + 1);
        }
        String cleaned = base.replaceAll("[^a-zA-Z0-9._-]", "_");
        if (cleaned.isBlank()) {
            return "banner-image";
        }
        return cleaned.length() > 200 ? cleaned.substring(0, 200) : cleaned;
    }

    private static String sha256Hex(byte[] bytes) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(bytes));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }
}
