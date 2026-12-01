package com.fintech.ekyc.service;

import org.springframework.stereotype.Component;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Deque;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Bộ ghi nhận chỉ số vận hành eKYC trong cửa sổ trượt 2000 giao dịch gần nhất.
 * Chỉ lưu decision, latency, errorCode và autoApproved — tuyệt đối không lưu điểm sinh trắc học hay PII.
 */
@Component
public class EkycMetricsRecorder {

    public static final int DEFAULT_WINDOW_SIZE = 2000;
    public static final int SLA_TARGET_MS = 1500;

    private record VerifyMetricSample(String decision, int latencyMs, String errorCode, boolean autoApproved) {
    }

    private final int maxWindow;
    private final long startedAtMs;
    private final Deque<VerifyMetricSample> samples;

    public EkycMetricsRecorder() {
        this(DEFAULT_WINDOW_SIZE);
    }

    EkycMetricsRecorder(int maxWindow) {
        this.maxWindow = Math.max(1, maxWindow);
        this.startedAtMs = System.currentTimeMillis();
        this.samples = new ArrayDeque<>(this.maxWindow);
    }

    public synchronized void recordVerify(String decision, int latencyMs, String errorCode, boolean autoApproved) {
        if (samples.size() >= maxWindow) {
            samples.pollFirst();
        }
        String normalizedDecision = decision != null ? decision : "UNKNOWN";
        int boundedLatency = Math.max(0, latencyMs);
        String normalizedError = (errorCode != null && !errorCode.isBlank()) ? errorCode : null;
        samples.addLast(new VerifyMetricSample(normalizedDecision, boundedLatency, normalizedError, autoApproved));
    }

    public synchronized Map<String, Object> snapshot() {
        long approved = 0;
        long manualReview = 0;
        long rejected = 0;
        long autoApproved = 0;
        long slaBreaches = 0;
        List<Integer> latencies = new ArrayList<>(samples.size());
        Map<String, Long> errorCodes = new LinkedHashMap<>();

        for (VerifyMetricSample s : samples) {
            switch (s.decision()) {
                case "APPROVED" -> approved++;
                case "MANUAL_REVIEW" -> manualReview++;
                case "REJECTED" -> rejected++;
                default -> {
                }
            }
            if (s.autoApproved()) {
                autoApproved++;
            }
            if (s.latencyMs() > SLA_TARGET_MS) {
                slaBreaches++;
            }
            latencies.add(s.latencyMs());
            if (s.errorCode() != null) {
                errorCodes.merge(s.errorCode(), 1L, Long::sum);
            }
        }

        Collections.sort(latencies);
        double p50 = percentile(latencies, 0.50);
        double p95 = percentile(latencies, 0.95);
        int maxLatency = latencies.isEmpty() ? 0 : latencies.get(latencies.size() - 1);
        double uptimeSeconds = Math.round(((System.currentTimeMillis() - startedAtMs) / 100.0)) / 10.0;

        Map<String, Object> decisions = new LinkedHashMap<>();
        decisions.put("approved", approved);
        decisions.put("manualReview", manualReview);
        decisions.put("rejected", rejected);
        decisions.put("autoApproved", autoApproved);

        Map<String, Object> latency = new LinkedHashMap<>();
        latency.put("p50", p50);
        latency.put("p95", p95);
        latency.put("max", maxLatency);
        latency.put("slaTargetMs", SLA_TARGET_MS);
        latency.put("slaBreaches", slaBreaches);

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("windowSize", samples.size());
        result.put("uptimeSeconds", uptimeSeconds);
        result.put("decisions", decisions);
        result.put("latencyMs", latency);
        result.put("errorCodes", errorCodes);
        return result;
    }

    private static double percentile(List<Integer> sorted, double q) {
        if (sorted.isEmpty()) {
            return 0.0;
        }
        int index = (int) Math.ceil(q * sorted.size()) - 1;
        int bounded = Math.max(0, Math.min(sorted.size() - 1, index));
        return Math.round(sorted.get(bounded) * 10.0) / 10.0;
    }
}
