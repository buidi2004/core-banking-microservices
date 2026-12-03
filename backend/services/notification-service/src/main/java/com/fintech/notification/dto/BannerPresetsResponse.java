package com.fintech.notification.dto;

import java.util.List;

public record BannerPresetsResponse(
        List<ImagePreset> imagePresets,
        List<RouteOption> routeOptions,
        List<PlacementOption> placementOptions,
        List<CategoryOption> categoryOptions
) {
    public record ImagePreset(String id, String label, String mobileAssetPath, String webPreviewPath) {}
    public record RouteOption(String route, String label) {}
    public record PlacementOption(String value, String label) {}
    public record CategoryOption(String value, String label) {}
}
