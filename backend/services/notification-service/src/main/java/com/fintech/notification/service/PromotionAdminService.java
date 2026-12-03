package com.fintech.notification.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.common.audit.AuditEvent;
import com.fintech.notification.audit.AuditEventPublisher;
import com.fintech.notification.dto.BannerCampaignRequest;
import com.fintech.notification.dto.BannerPresetsResponse;
import com.fintech.notification.dto.BannerPresetsResponse.CategoryOption;
import com.fintech.notification.dto.BannerPresetsResponse.ImagePreset;
import com.fintech.notification.dto.BannerPresetsResponse.PlacementOption;
import com.fintech.notification.dto.BannerPresetsResponse.RouteOption;
import com.fintech.notification.dto.BannerReorderRequest;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.notification.WebSocketNotifier;
import com.fintech.notification.repository.PromotionRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.NoSuchElementException;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;

@Service
public class PromotionAdminService {

    private static final Logger log = LoggerFactory.getLogger(PromotionAdminService.class);

    private static final Set<String> VALID_PLACEMENTS = Set.of(
            "ALL", "HOME_CAROUSEL", "HOME_SLANTED", "PROMO_HUB"
    );

    private static final Set<String> VALID_TEXT_TONES = Set.of(
            "AUTO", "DARK", "LIGHT"
    );

    private static final Pattern SAFE_HEX_COLOR_PATTERN =
            Pattern.compile("^#[0-9a-fA-F]{6}$");

    private static final Pattern SAFE_ROUTE_PATTERN =
            Pattern.compile("^/[a-zA-Z0-9/_-]+(\\?[a-zA-Z0-9_=&-]+)?$");

    private static final Pattern SAFE_ASSET_PATTERN =
            Pattern.compile("^assets/images/[a-zA-Z0-9_./-]+$");

    private static final Pattern SAFE_MEDIA_PATH_PATTERN =
            Pattern.compile("^(/api/v1)?/promotions/media/[0-9a-fA-F-]+$");

    private static final Map<String, String> CATEGORY_DEFAULT_IMAGES = Map.of(
            "deposit", "assets/images/banners/clean_visa_banner.png",
            "referral", "assets/images/banners/vietnam_halong_bay.jpg",
            "savings", "assets/images/banners/clean_stellar_banner.png",
            "bills", "assets/images/banners/clean_jcb_banner.png",
            "p2p", "assets/images/banners/vietnam_phu_quoc.jpg",
            "car", "assets/images/banners/banner_luxury_car.jpg",
            "travel", "assets/images/banners/banner_tropical_travel.jpg"
    );

    private static final List<ImagePreset> IMAGE_PRESETS = List.of(
            new ImagePreset("halong_bay", "Vịnh Hạ Long (Giới thiệu / Du lịch)", "assets/images/banners/vietnam_halong_bay.jpg", "/banners/vietnam_halong_bay.jpg"),
            new ImagePreset("clean_visa", "Thẻ Visa & Nạp tiền (Tòa nhà hiện đại)", "assets/images/banners/clean_visa_banner.png", "/banners/clean_visa_banner.png"),
            new ImagePreset("clean_stellar", "Tiết kiệm & Thẻ Stellar", "assets/images/banners/clean_stellar_banner.png", "/banners/clean_stellar_banner.png"),
            new ImagePreset("clean_jcb", "Ưu đãi Hóa đơn & JCB", "assets/images/banners/clean_jcb_banner.png", "/banners/clean_jcb_banner.png"),
            new ImagePreset("phu_quoc", "Đảo Ngọc Phú Quốc (P2P / Nghỉ dưỡng)", "assets/images/banners/vietnam_phu_quoc.jpg", "/banners/vietnam_phu_quoc.jpg"),
            new ImagePreset("trang_an", "Non nước Tràng An", "assets/images/banners/vietnam_trang_an.jpg", "/banners/vietnam_trang_an.jpg"),
            new ImagePreset("golden_bridge", "Cầu Vàng Bà Nà Hills", "assets/images/banners/vietnam_danang_golden_bridge.jpg", "/banners/vietnam_danang_golden_bridge.jpg"),
            new ImagePreset("clean_thailand", "Du lịch Quốc tế", "assets/images/banners/clean_thailand_banner.png", "/banners/clean_thailand_banner.png"),
            new ImagePreset("luxury_car", "Vay mua xe / Trả góp", "assets/images/banners/banner_luxury_car.jpg", "/banners/banner_luxury_car.jpg"),
            new ImagePreset("tropical_travel", "Du lịch hè rực rỡ", "assets/images/banners/banner_tropical_travel.jpg", "/banners/banner_tropical_travel.jpg"),
            new ImagePreset("smartphone_tech", "Công nghệ & Ví số", "assets/images/banners/banner_smartphone_tech.jpg", "/banners/banner_smartphone_tech.jpg"),
            new ImagePreset("highlands_drip", "Ẩm thực & Cà phê", "assets/images/banners/highlands_drip.webp", "/banners/highlands_drip.webp"),
            new ImagePreset("slanted_travel", "Ảnh ghép chéo Du lịch hè", "assets/images/banners/slanted_travel_photo.jpg", "/banners/slanted_travel_photo.jpg")
    );

    private static final List<RouteOption> ROUTE_OPTIONS = List.of(
            new RouteOption("/referral", "Giới thiệu bạn bè (/referral)"),
            new RouteOption("/deposit", "Nạp tiền vào ví (/deposit)"),
            new RouteOption("/savings", "Mở sổ tiết kiệm (/savings)"),
            new RouteOption("/bills", "Thanh toán hóa đơn (/bills)"),
            new RouteOption("/transfer", "Chuyển tiền P2P (/transfer)"),
            new RouteOption("/promotions", "Trung tâm Ưu đãi (/promotions)"),
            new RouteOption("/cards", "Quản lý thẻ (/cards)"),
            new RouteOption("/bills/quick-loan", "Vay nhanh (/bills/quick-loan)"),
            new RouteOption("/imedia-flight", "Đặt vé máy bay (/imedia-flight)"),
            new RouteOption("/bills/lottery", "Xổ số Vietlott (/bills/lottery)"),
            new RouteOption("/scan-qr", "Quét mã QR (/scan-qr)"),
            new RouteOption("/all-services", "Tất cả dịch vụ (/all-services)")
    );

    private static final List<PlacementOption> PLACEMENT_OPTIONS = List.of(
            new PlacementOption("ALL", "Tất cả vị trí (Trang chủ + Trung tâm Ưu đãi)"),
            new PlacementOption("HOME_CAROUSEL", "Carousel Banner Trang chủ"),
            new PlacementOption("HOME_SLANTED", "Banner Chéo thứ 2 Trang chủ"),
            new PlacementOption("PROMO_HUB", "Trung tâm Ưu đãi (Tab Ưu đãi)")
    );

    private static final List<CategoryOption> CATEGORY_OPTIONS = List.of(
            new CategoryOption("referral", "Giới thiệu bạn bè (referral)"),
            new CategoryOption("deposit", "Nạp tiền / Chào bạn mới (deposit)"),
            new CategoryOption("savings", "Tiết kiệm (savings)"),
            new CategoryOption("bills", "Hóa đơn & Tiện ích (bills)"),
            new CategoryOption("p2p", "Chuyển tiền P2P (p2p)"),
            new CategoryOption("car", "Vay mua xe / Trả góp (car)"),
            new CategoryOption("travel", "Du lịch & Vé máy bay (travel)"),
            new CategoryOption("custom", "Chiến dịch khác (custom)")
    );

    private final PromotionRepository promotionRepository;
    private final ObjectMapper objectMapper;
    private final AuditEventPublisher auditEventPublisher;
    private final WebSocketNotifier webSocketNotifier;

    public PromotionAdminService(
            PromotionRepository promotionRepository,
            ObjectMapper objectMapper,
            AuditEventPublisher auditEventPublisher,
            WebSocketNotifier webSocketNotifier) {
        this.promotionRepository = promotionRepository;
        this.objectMapper = objectMapper;
        this.auditEventPublisher = auditEventPublisher;
        this.webSocketNotifier = webSocketNotifier;
    }

    @Transactional(readOnly = true)
    public List<Promotion> listCampaigns(String statusFilter, String placementFilter, String search) {
        String normalizedStatus = statusFilter == null ? "NON_DELETED" : statusFilter.trim().toUpperCase(Locale.ROOT);
        String normalizedPlacement = placementFilter == null ? "ALL_FILTER" : placementFilter.trim().toUpperCase(Locale.ROOT);
        String query = search == null ? "" : search.trim().toLowerCase(Locale.ROOT);
        Instant now = Instant.now();

        return promotionRepository.findAllByOrderByDisplayOrderAscCreatedAtDesc().stream()
                .filter(p -> matchesStatus(p, normalizedStatus, now))
                .filter(p -> "ALL_FILTER".equals(normalizedPlacement)
                        || normalizedPlacement.equalsIgnoreCase(p.getPlacement()))
                .filter(p -> query.isEmpty() || matchesSearch(p, query))
                .toList();
    }

    @Transactional(readOnly = true)
    public Promotion getCampaign(UUID id) {
        return promotionRepository.findById(id)
                .orElseThrow(() -> new NoSuchElementException("Không tìm thấy banner ID: " + id));
    }

    @Transactional
    public Promotion createCampaign(BannerCampaignRequest req, String actorId) {
        validateRequest(req);
        Promotion promotion = new Promotion();
        promotion.setCreatedBy(actorId);
        promotion.setRewardClaimed(0L);
        promotion.setParticipantsCount(0);
        promotion.setDeleted(false);

        int nextOrder = req.getDisplayOrder() != null
                ? req.getDisplayOrder()
                : promotionRepository.findByDeletedFalseOrderByDisplayOrderAscCreatedAtDesc().stream()
                .map(Promotion::getDisplayOrder)
                .filter(o -> o != null)
                .max(Comparator.naturalOrder())
                .orElse(0) + 1;

        applyFields(promotion, req, nextOrder, actorId);
        Promotion saved = promotionRepository.save(promotion);

        publishAudit("BANNER_CREATED", saved.getId().toString(), actorId,
                "Tạo banner mới: " + saved.getName());
        broadcastUpdate("CREATED", saved.getId().toString());
        return saved;
    }

    @Transactional
    public Promotion updateCampaign(UUID id, BannerCampaignRequest req, String actorId) {
        validateRequest(req);
        Promotion promotion = getCampaign(id);
        int order = req.getDisplayOrder() != null
                ? req.getDisplayOrder()
                : (promotion.getDisplayOrder() != null ? promotion.getDisplayOrder() : 0);

        applyFields(promotion, req, order, actorId);
        Promotion saved = promotionRepository.save(promotion);

        publishAudit("BANNER_UPDATED", saved.getId().toString(), actorId,
                "Cập nhật banner: " + saved.getName());
        broadcastUpdate("UPDATED", saved.getId().toString());
        return saved;
    }

    @Transactional
    public Promotion toggleStatus(UUID id, boolean active, String actorId) {
        Promotion promotion = getCampaign(id);
        if (promotion.isDeleted()) {
            throw new IllegalArgumentException("Không thể bật/tắt banner đã xóa. Hãy khôi phục trước.");
        }
        promotion.setActive(active);
        promotion.setUpdatedBy(actorId);
        Promotion saved = promotionRepository.save(promotion);

        publishAudit("BANNER_TOGGLED", saved.getId().toString(), actorId,
                (active ? "Bật hiển thị banner: " : "Tạm ẩn banner: ") + saved.getName());
        broadcastUpdate("TOGGLED", saved.getId().toString());
        return saved;
    }

    @Transactional
    public List<Promotion> reorderCampaigns(BannerReorderRequest req, String actorId) {
        List<Promotion> toSave = new ArrayList<>();
        for (BannerReorderRequest.BannerOrderItem item : req.getItems()) {
            Promotion p = getCampaign(item.getId());
            p.setDisplayOrder(item.getDisplayOrder());
            p.setUpdatedBy(actorId);
            toSave.add(p);
        }
        List<Promotion> saved = promotionRepository.saveAll(toSave);
        publishAudit("BANNER_REORDERED", "BATCH", actorId,
                "Cập nhật thứ tự hiển thị cho " + saved.size() + " banner");
        broadcastUpdate("REORDERED", "BATCH");
        return promotionRepository.findByDeletedFalseOrderByDisplayOrderAscCreatedAtDesc();
    }

    @Transactional
    public Promotion softDeleteCampaign(UUID id, String actorId) {
        Promotion promotion = getCampaign(id);
        promotion.setDeleted(true);
        promotion.setActive(false);
        promotion.setDeletedAt(Instant.now());
        promotion.setUpdatedBy(actorId);
        Promotion saved = promotionRepository.save(promotion);

        publishAudit("BANNER_DELETED", saved.getId().toString(), actorId,
                "Xóa mềm banner: " + saved.getName());
        broadcastUpdate("DELETED", saved.getId().toString());
        return saved;
    }

    @Transactional
    public Promotion restoreCampaign(UUID id, String actorId) {
        Promotion promotion = getCampaign(id);
        promotion.setDeleted(false);
        promotion.setDeletedAt(null);
        promotion.setUpdatedBy(actorId);
        Promotion saved = promotionRepository.save(promotion);

        publishAudit("BANNER_RESTORED", saved.getId().toString(), actorId,
                "Khôi phục banner: " + saved.getName());
        broadcastUpdate("RESTORED", saved.getId().toString());
        return saved;
    }

    public BannerPresetsResponse getPresetsAndRoutes() {
        return new BannerPresetsResponse(
                IMAGE_PRESETS,
                ROUTE_OPTIONS,
                PLACEMENT_OPTIONS,
                CATEGORY_OPTIONS
        );
    }

    private void validateRequest(BannerCampaignRequest req) {
        if (!req.getEndDate().isAfter(req.getStartDate())) {
            throw new IllegalArgumentException("Ngày kết thúc phải sau ngày bắt đầu");
        }
        String placement = normalizePlacement(req.getPlacement());
        if (!VALID_PLACEMENTS.contains(placement)) {
            throw new IllegalArgumentException("Vị trí hiển thị không hợp lệ: " + placement);
        }
        normalizeRoute(req.getTargetRoute());
        normalizeImageUrl(req.getImageUrl());
        if (req.getCardImageUrl() != null && !req.getCardImageUrl().isBlank()) {
            normalizeImageUrl(req.getCardImageUrl());
        }
        normalizeOverlayOpacity(req.getOverlayOpacity());
        normalizeOverlayColor(req.getOverlayColor());
        normalizeTextTone(req.getTextTone());
    }

    private void applyFields(Promotion promotion, BannerCampaignRequest req, int displayOrder, String actorId) {
        String category = normalizeCategory(req.getCategory(), req.getType());
        String type = (req.getType() != null && !req.getType().isBlank())
                ? req.getType().trim().toUpperCase(Locale.ROOT)
                : category.toUpperCase(Locale.ROOT);
        String placement = normalizePlacement(req.getPlacement());
        String badge = (req.getBadgeText() != null && !req.getBadgeText().isBlank())
                ? req.getBadgeText().trim()
                : type;
        String highlightText = (req.getHighlightText() != null && !req.getHighlightText().isBlank())
                ? req.getHighlightText().trim()
                : "TỪ SEN HỒNG BANK";
        String buttonText = (req.getButtonText() != null && !req.getButtonText().isBlank())
                ? req.getButtonText().trim()
                : "Khám phá";
        String route = normalizeRoute(req.getTargetRoute());
        String imageUrl = normalizeImageUrl(req.getImageUrl());
        if (imageUrl == null) {
            imageUrl = CATEGORY_DEFAULT_IMAGES.getOrDefault(category, "assets/images/banners/clean_visa_banner.png");
        }

        long rewardAmount = req.getRewardAmount() != null ? req.getRewardAmount() : 0L;
        long maxPerUser = req.getMaxRewardPerUser() != null ? req.getMaxRewardPerUser() : rewardAmount;
        long targetAmount = req.getTargetAmount() != null ? req.getTargetAmount() : 0L;
        long totalBudget = req.getTotalRewardBudget() != null ? req.getTotalRewardBudget() : 0L;
        int participantLimit = req.getParticipantLimit() != null ? req.getParticipantLimit() : 0;

        int overlayOpacity = normalizeOverlayOpacity(req.getOverlayOpacity());
        String overlayColor = normalizeOverlayColor(req.getOverlayColor());
        String textTone = normalizeTextTone(req.getTextTone());
        String resolvedName = resolveCampaignName(req.getName(), route, imageUrl);

        promotion.setName(resolvedName);
        promotion.setDescription(req.getDescription() != null ? req.getDescription().trim() : "");
        promotion.setType(type);
        promotion.setCategory(category);
        promotion.setPlacement(placement);
        promotion.setDisplayOrder(displayOrder);
        promotion.setBadgeText(badge);
        promotion.setHighlightText(highlightText);
        promotion.setButtonText(buttonText);
        promotion.setTargetRoute(route);
        promotion.setImageUrl(imageUrl);
        promotion.setOverlayOpacity(overlayOpacity);
        promotion.setOverlayColor(overlayColor);
        promotion.setTextTone(textTone);
        promotion.setTargetAmount(targetAmount);
        promotion.setRewardAmount(rewardAmount);
        promotion.setMaxRewardPerUser(maxPerUser);
        promotion.setTotalRewardBudget(totalBudget);
        promotion.setParticipantLimit(participantLimit);
        promotion.setStartDate(req.getStartDate());
        promotion.setEndDate(req.getEndDate());
        promotion.setActive(req.getActive() == null || req.getActive());
        promotion.setUpdatedBy(actorId);
        promotion.setRulesJson(buildSyncedRulesJson(
                req.getRulesJson() != null ? req.getRulesJson() : promotion.getRulesJson(),
                category, badge, buttonText, route, imageUrl, req.getCardImageUrl(),
                overlayOpacity, overlayColor, textTone
        ));
    }

    private String buildSyncedRulesJson(
            String rawExistingOrInput,
            String category,
            String badge,
            String buttonText,
            String route,
            String imageUrl,
            String cardImageUrl,
            int overlayOpacity,
            String overlayColor,
            String textTone) {
        Map<String, Object> map = new LinkedHashMap<>();
        if (rawExistingOrInput != null && !rawExistingOrInput.isBlank()) {
            try {
                Map<String, Object> parsed = objectMapper.readValue(
                        rawExistingOrInput, new TypeReference<Map<String, Object>>() {});
                if (parsed != null) {
                    map.putAll(parsed);
                }
            } catch (Exception e) {
                throw new IllegalArgumentException("rulesJson phải là JSON object hợp lệ");
            }
        }
        Object previousImagePath = map.get("imagePath");
        Object previousCardPath = map.get("cardImagePath");
        map.put("category", category);
        map.put("badge", badge);
        map.put("buttonText", buttonText);
        map.put("route", route);
        map.put("imagePath", imageUrl);
        map.put("overlayOpacity", overlayOpacity);
        if (overlayColor != null) {
            map.put("overlayColor", overlayColor);
        } else {
            map.remove("overlayColor");
        }
        map.put("textTone", textTone);
        if (cardImageUrl != null && !cardImageUrl.isBlank()) {
            map.put("cardImagePath", cardImageUrl.trim());
        } else if (previousCardPath == null || previousCardPath.equals(previousImagePath)) {
            map.put("cardImagePath", imageUrl);
        }
        try {
            return objectMapper.writeValueAsString(map);
        } catch (Exception e) {
            throw new IllegalArgumentException("Không thể tuần tự hóa rulesJson", e);
        }
    }

    private static String normalizePlacement(String raw) {
        if (raw == null || raw.isBlank()) {
            return "ALL";
        }
        return raw.trim().toUpperCase(Locale.ROOT);
    }

    private static String normalizeCategory(String category, String type) {
        if (category != null && !category.isBlank()) {
            return category.trim().toLowerCase(Locale.ROOT);
        }
        if (type != null && !type.isBlank()) {
            String lower = type.trim().toLowerCase(Locale.ROOT);
            if ("bill".equals(lower)) return "bills";
            if ("transaction_count".equals(lower)) return "p2p";
            return lower;
        }
        return "custom";
    }

    private static String normalizeRoute(String rawRoute) {
        if (rawRoute == null || rawRoute.isBlank()) {
            return "/promotions";
        }
        String trimmed = rawRoute.trim();
        if (trimmed.contains("..") || !SAFE_ROUTE_PATTERN.matcher(trimmed).matches()) {
            throw new IllegalArgumentException("Route điều hướng không hợp lệ (ví dụ hợp lệ: /referral, /deposit)");
        }
        return trimmed;
    }

    private static String normalizeImageUrl(String rawUrl) {
        if (rawUrl == null || rawUrl.isBlank()) {
            return null;
        }
        String trimmed = rawUrl.trim();
        String lower = trimmed.toLowerCase(Locale.ROOT);
        if (lower.startsWith("javascript:") || lower.startsWith("data:text/") || lower.startsWith("data:image/svg")) {
            throw new IllegalArgumentException("URL ảnh không được phép vì lý do bảo mật");
        }
        if (SAFE_ASSET_PATTERN.matcher(trimmed).matches() && !trimmed.contains("..")) {
            return trimmed;
        }
        if (SAFE_MEDIA_PATH_PATTERN.matcher(trimmed).matches()) {
            return trimmed.startsWith("/api/v1") ? trimmed.substring("/api/v1".length()) : trimmed;
        }
        if (lower.startsWith("https://") || lower.startsWith("http://")) {
            return trimmed;
        }
        throw new IllegalArgumentException(
                "Đường dẫn ảnh phải là preset (assets/images/...), ảnh đã upload (/promotions/media/{id}) hoặc URL http(s)://");
    }

    private static String resolveCampaignName(String rawName, String route, String imageUrl) {
        if (rawName != null && !rawName.isBlank()) {
            return rawName.trim();
        }
        if (route != null && !route.isBlank()) {
            return "Banner " + route;
        }
        if (imageUrl != null && !imageUrl.isBlank()) {
            return "Banner quảng cáo";
        }
        return "Banner Sen Hồng";
    }

    private static int normalizeOverlayOpacity(Integer raw) {
        if (raw == null) {
            return 0;
        }
        if (raw < 0 || raw > 95) {
            throw new IllegalArgumentException("Độ phủ lớp mờ phải nằm trong khoảng 0 đến 95%");
        }
        return raw;
    }

    private static String normalizeOverlayColor(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String trimmed = raw.trim();
        if (!SAFE_HEX_COLOR_PATTERN.matcher(trimmed).matches()) {
            throw new IllegalArgumentException("Màu lớp phủ phải có dạng mã Hex #RRGGBB (ví dụ #FFFFFF hoặc #0F172A)");
        }
        return trimmed.toUpperCase(Locale.ROOT);
    }

    private static String normalizeTextTone(String raw) {
        if (raw == null || raw.isBlank()) {
            return "AUTO";
        }
        String normalized = raw.trim().toUpperCase(Locale.ROOT);
        if (!VALID_TEXT_TONES.contains(normalized)) {
            throw new IllegalArgumentException("Tông màu chữ chỉ chấp nhận AUTO, DARK hoặc LIGHT");
        }
        return normalized;
    }

    private static boolean matchesStatus(Promotion p, String statusFilter, Instant now) {
        return switch (statusFilter) {
            case "ALL" -> true;
            case "DELETED" -> p.isDeleted();
            case "ACTIVE" -> !p.isDeleted() && p.isActive()
                    && (p.getStartDate() == null || !now.isBefore(p.getStartDate()))
                    && (p.getEndDate() == null || !now.isAfter(p.getEndDate()));
            case "INACTIVE" -> !p.isDeleted() && !p.isActive();
            case "SCHEDULED" -> !p.isDeleted() && p.isActive()
                    && p.getStartDate() != null && now.isBefore(p.getStartDate());
            case "EXPIRED" -> !p.isDeleted()
                    && p.getEndDate() != null && now.isAfter(p.getEndDate());
            default -> !p.isDeleted(); // NON_DELETED
        };
    }

    private static boolean matchesSearch(Promotion p, String query) {
        return contains(p.getName(), query)
                || contains(p.getDescription(), query)
                || contains(p.getBadgeText(), query)
                || contains(p.getCategory(), query)
                || contains(p.getTargetRoute(), query);
    }

    private static boolean contains(String value, String query) {
        return value != null && value.toLowerCase(Locale.ROOT).contains(query);
    }

    private void publishAudit(String action, String resourceId, String actorId, String details) {
        if (auditEventPublisher == null) return;
        try {
            auditEventPublisher.publish(new AuditEvent(
                    UUID.randomUUID(),
                    Instant.now(),
                    "notification-service",
                    action,
                    "PROMOTION_BANNER",
                    resourceId,
                    actorId,
                    null, null, null, null, null, null, null,
                    details
            ));
        } catch (Exception e) {
            log.warn("Failed to publish banner audit event {}: {}", action, e.getMessage());
        }
    }

    private void broadcastUpdate(String action, String resourceId) {
        if (webSocketNotifier == null) return;
        try {
            webSocketNotifier.pushPromotionsUpdated(action, resourceId);
        } catch (Exception e) {
            log.warn("Failed to broadcast banner update {}: {}", action, e.getMessage());
        }
    }
}
