package com.fintech.ekyc.attestation;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.port.CameraAttestationPort;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Production implementation của {@link CameraAttestationPort} (AI-2).
 * Kiểm tra metadata phần cứng Camera2/AVFoundation, phát hiện camera ảo/giả lập/hook
 * và xác minh tính đơn điệu thời gian cảm biến chống video/frame injection.
 */
@Primary
@Component
@RequiredArgsConstructor
public class CameraAttestationValidator implements CameraAttestationPort {

    private static final Set<String> ALLOWED_PLATFORMS = Set.of("android", "ios");
    private static final long MIN_TIMESTAMPS_SPAN_NS = 5_000_000L; // 5 ms
    private static final long MIN_SYNTHETIC_JITTER_NS = 5_000L;    // 5 us

    private final EkycProperties properties;

    @Override
    public CameraAttestationResult validate(
            Map<String, Object> cameraAttestation,
            int auxFrameCount,
            String purpose) {
        return validateWithMedia(cameraAttestation, auxFrameCount, purpose, null);
    }

    @Override
    public CameraAttestationResult validateWithMedia(
            Map<String, Object> cameraAttestation,
            int auxFrameCount,
            String purpose,
            String selfieSha256) {

        EkycProperties.Camera.Attestation cfg = properties.getCamera().getAttestation();
        if (!cfg.isEnabled()) {
            return CameraAttestationResult.skipped("Camera attestation disabled by configuration");
        }

        if (cameraAttestation == null || cameraAttestation.isEmpty()) {
            if (cfg.isStrictMode()) {
                return rejected(
                        "EKYC_CAMERA_ATTESTATION_MISSING",
                        "Thiếu thông tin chứng thực phần cứng camera. Vui lòng cập nhật ứng dụng và thử lại.",
                        Map.of("strictMode", true, "purpose", safeStr(purpose))
                );
            }
            return CameraAttestationResult.skipped("No cameraAttestation supplied (non-strict mode)");
        }

        String platform = asLowerString(cameraAttestation.get("platform"));
        String cameraId = asString(cameraAttestation.get("cameraId"));
        String lensFacing = asUpperString(cameraAttestation.get("lensFacing"));
        String deviceType = asUpperString(cameraAttestation.get("deviceType"));
        String hardwareLevel = asUpperString(cameraAttestation.get("hardwareLevel"));
        boolean isVirtualOrExternal = asBoolean(cameraAttestation.get("isVirtualOrExternal"));
        boolean isEmulator = asBoolean(cameraAttestation.get("isEmulator"));
        boolean isDebuggerConnected = asBoolean(cameraAttestation.get("isDebuggerConnected"));
        boolean suspiciousHooksDetected = asBoolean(cameraAttestation.get("suspiciousHooksDetected"));
        boolean virtualDisplayDetected = asBoolean(cameraAttestation.get("virtualDisplayDetected"));
        List<String> hookIndicators = asStringList(cameraAttestation.get("hookIndicators"));

        Map<String, Object> diagnostics = new LinkedHashMap<>();
        diagnostics.put("platform", platform);
        diagnostics.put("cameraId", cameraId);
        diagnostics.put("lensFacing", lensFacing);
        diagnostics.put("deviceType", deviceType);
        diagnostics.put("hardwareLevel", hardwareLevel);
        diagnostics.put("isVirtualOrExternal", isVirtualOrExternal);
        diagnostics.put("isEmulator", isEmulator);
        diagnostics.put("isDebuggerConnected", isDebuggerConnected);
        diagnostics.put("suspiciousHooksDetected", suspiciousHooksDetected);
        diagnostics.put("purpose", safeStr(purpose));
        diagnostics.put("strictMode", cfg.isStrictMode());

        if (cfg.isStrictMode() && !ALLOWED_PLATFORMS.contains(platform)) {
            return rejected(
                    "EKYC_CAMERA_ATTESTATION_INVALID",
                    "Thông tin nền tảng camera không hợp lệ.",
                    diagnostics
            );
        }

        if (cfg.isRejectExternalOrVirtual() && isExternalOrVirtualSource(
                lensFacing, hardwareLevel, deviceType, cameraId, isVirtualOrExternal)) {
            return rejected(
                    "EKYC_VIRTUAL_CAMERA_DETECTED",
                    "Phát hiện camera ảo hoặc thiết bị ghi hình ngoài không được phép xác thực.",
                    diagnostics
            );
        }

        if (cfg.isRequireFrontLens() && !"FRONT".equals(lensFacing)) {
            if (!lensFacing.isEmpty() || cfg.isStrictMode()) {
                return rejected(
                        "EKYC_CAMERA_INVALID_LENS",
                        "Xác thực sinh trắc học yêu cầu sử dụng camera trước tích hợp trên thiết bị.",
                        diagnostics
                );
            }
        }

        if ((cfg.isRejectEmulator() || cfg.isStrictMode()) && isEmulator) {
            return rejected(
                    "EKYC_EMULATOR_CAMERA_BLOCKED",
                    "Không cho phép thực hiện xác thực khuôn mặt trên trình giả lập.",
                    diagnostics
            );
        }

        if (suspiciousHooksDetected || !hookIndicators.isEmpty()) {
            diagnostics.put("hookIndicators", hookIndicators);
            return rejected(
                    "EKYC_CAMERA_TAMPERING_DETECTED",
                    "Phát hiện dấu hiệu can thiệp hoặc hook luồng camera trên thiết bị.",
                    diagnostics
            );
        }

        if (cfg.isStrictMode() && isDebuggerConnected) {
            return rejected(
                    "EKYC_CAMERA_DEBUGGER_DETECTED",
                    "Không cho phép xác thực camera khi đang gắn trình gỡ lỗi.",
                    diagnostics
            );
        }

        if ((cfg.isStrictMode() || cfg.isRejectExternalOrVirtual()) && virtualDisplayDetected) {
            diagnostics.put("virtualDisplayDetected", true);
            return rejected(
                    "EKYC_SCREEN_SHARING_DETECTED",
                    "Phát hiện màn hình ảo hoặc chia sẻ màn hình đang hoạt động.",
                    diagnostics
            );
        }

        List<Long> timestamps;
        try {
            timestamps = asLongList(cameraAttestation.get("sensorTimestampsNs"));
        } catch (IllegalArgumentException badType) {
            return rejected(
                    "EKYC_CAMERA_INJECTION_SUSPECTED",
                    "Dữ liệu thời gian cảm biến camera sai định dạng.",
                    diagnostics
            );
        }

        List<Long> exposures;
        List<Long> isos;
        try {
            exposures = asLongList(cameraAttestation.get("exposureTimesNs"));
            isos = asLongList(cameraAttestation.get("isoValues"));
        } catch (IllegalArgumentException badType) {
            return rejected(
                    "EKYC_CAMERA_INJECTION_SUSPECTED",
                    "Thông số phơi sáng/ISO cảm biến camera không hợp lệ.",
                    diagnostics
            );
        }

        diagnostics.put("timestampCount", timestamps.size());
        diagnostics.put("exposureSampleCount", exposures.size());
        diagnostics.put("isoSampleCount", isos.size());

        int minSamples = Math.max(1, cfg.getMinTimestampSamples());
        if (cfg.isStrictMode() && timestamps.size() < minSamples) {
            return rejected(
                    "EKYC_CAMERA_ATTESTATION_INCOMPLETE",
                    "Thiếu chuỗi thời gian cảm biến để xác thực luồng camera trực tiếp.",
                    diagnostics
            );
        }

        if (!timestamps.isEmpty()) {
            for (Long ts : timestamps) {
                if (ts == null || ts <= 0L) {
                    return rejected(
                            "EKYC_CAMERA_INJECTION_SUSPECTED",
                            "Thời gian cảm biến camera không hợp lệ (<= 0).",
                            diagnostics
                    );
                }
            }
            if (timestamps.size() >= 2) {
                long minDelta = Long.MAX_VALUE;
                long maxDelta = Long.MIN_VALUE;
                for (int i = 1; i < timestamps.size(); i++) {
                    long delta = timestamps.get(i) - timestamps.get(i - 1);
                    if (delta <= 0L) {
                        diagnostics.put("nonMonotonicAtIndex", i);
                        return rejected(
                                "EKYC_CAMERA_INJECTION_SUSPECTED",
                                "Chuỗi thời gian cảm biến camera không đơn điệu (nghi vấn phát lại/tiêm luồng ảnh giả).",
                                diagnostics
                        );
                    }
                    minDelta = Math.min(minDelta, delta);
                    maxDelta = Math.max(maxDelta, delta);
                }
                long spanNs = timestamps.get(timestamps.size() - 1) - timestamps.get(0);
                diagnostics.put("timestampSpanMs", spanNs / 1_000_000.0);
                diagnostics.put("timestampJitterNs", maxDelta - minDelta);

                if (auxFrameCount >= 1 && spanNs < MIN_TIMESTAMPS_SPAN_NS && cfg.isStrictMode()) {
                    return rejected(
                            "EKYC_CAMERA_INJECTION_SUSPECTED",
                            "Khoảng thời gian giữa các khung hình thử thách quá ngắn bất thường (nghi vấn tiêm ảnh hàng loạt).",
                            diagnostics
                    );
                }
                if (cfg.isStrictMode() && timestamps.size() >= 4 && (maxDelta - minDelta) < MIN_SYNTHETIC_JITTER_NS) {
                    return rejected(
                            "EKYC_CAMERA_INJECTION_SUSPECTED",
                            "Nhịp khung hình cảm biến đều tuyệt đối bất thường (nghi vấn luồng video tổng hợp).",
                            diagnostics
                    );
                }
            }
        }

        if (cfg.isStrictMode() && (hasNonPositiveValue(exposures) || hasNonPositiveValue(isos))) {
            return rejected(
                    "EKYC_CAMERA_INJECTION_SUSPECTED",
                    "Thông số phơi sáng hoặc ISO cảm biến không hợp lệ.",
                    diagnostics
            );
        }

        if ("android".equals(platform) && cameraAttestation.containsKey("frameHashes")) {
            List<String> frameHashes = asStringList(cameraAttestation.get("frameHashes"));
            if (cfg.isStrictMode() && !timestamps.isEmpty() && frameHashes.size() != timestamps.size()) {
                diagnostics.put("frameHashCount", frameHashes.size());
                return rejected(
                        "EKYC_CAMERA_INJECTION_SUSPECTED",
                        "Chuỗi băm khung hình không khớp với số lượng dấu thời gian cảm biến.",
                        diagnostics
                );
            }
            if (cfg.isStrictMode() && selfieSha256 != null && !selfieSha256.isBlank()
                    && !frameHashes.contains(selfieSha256.trim())) {
                diagnostics.put("selfieHashMatched", false);
                return rejected(
                        "EKYC_CAMERA_INJECTION_SUSPECTED",
                        "Ảnh selfie giải mã không khớp dấu vân tay khung hình từ camera phần cứng.",
                        diagnostics
                );
            }
        }

        return new CameraAttestationResult(
                true,
                Status.VERIFIED,
                null,
                "OK",
                null,
                diagnostics
        );
    }

    private static boolean isExternalOrVirtualSource(
            String lensFacing,
            String hardwareLevel,
            String deviceType,
            String cameraId,
            boolean explicitFlag) {
        if (explicitFlag) return true;
        if ("EXTERNAL".equals(lensFacing) || "EXTERNAL".equals(hardwareLevel)) return true;
        String combined = (deviceType + " " + cameraId).toUpperCase(Locale.ROOT);
        return combined.contains("VIRTUAL")
                || combined.contains("EXTERNAL")
                || combined.contains("CONTINUITY")
                || combined.contains("DESK_VIEW")
                || combined.contains("VCAM")
                || combined.contains("DROIDCAM")
                || combined.contains("OBS");
    }

    private static CameraAttestationResult rejected(
            String code,
            String message,
            Map<String, Object> diagnostics) {
        return new CameraAttestationResult(
                false,
                Status.REJECTED,
                code,
                message,
                "SELFIE",
                diagnostics
        );
    }

    private static boolean hasNonPositiveValue(List<Long> values) {
        for (Long v : values) {
            if (v == null || v <= 0L) {
                return true;
            }
        }
        return false;
    }

    private static List<Long> asLongList(Object raw) {
        if (raw == null) return List.of();
        if (!(raw instanceof List<?> list)) {
            throw new IllegalArgumentException("Expected list of numbers");
        }
        List<Long> out = new ArrayList<>(list.size());
        for (Object item : list) {
            if (item instanceof Number n) {
                out.add(n.longValue());
            } else if (item instanceof String s && !s.isBlank()) {
                try {
                    out.add(Long.parseLong(s.trim()));
                } catch (NumberFormatException e) {
                    throw new IllegalArgumentException("Invalid numeric element", e);
                }
            } else {
                throw new IllegalArgumentException("Invalid element type");
            }
        }
        return out;
    }

    private static List<String> asStringList(Object raw) {
        if (!(raw instanceof List<?> list)) return List.of();
        List<String> out = new ArrayList<>(list.size());
        for (Object item : list) {
            if (item != null) {
                String s = item.toString().trim();
                if (!s.isEmpty()) out.add(s);
            }
        }
        return out;
    }

    private static String asString(Object raw) {
        return raw == null ? "" : String.valueOf(raw).trim();
    }

    private static String asUpperString(Object raw) {
        return asString(raw).toUpperCase(Locale.ROOT);
    }

    private static String asLowerString(Object raw) {
        return asString(raw).toLowerCase(Locale.ROOT);
    }

    private static String safeStr(String s) {
        return s == null ? "" : s;
    }

    private static boolean asBoolean(Object raw) {
        if (raw instanceof Boolean b) return b;
        if (raw instanceof String s) return Boolean.parseBoolean(s.trim());
        return false;
    }
}
