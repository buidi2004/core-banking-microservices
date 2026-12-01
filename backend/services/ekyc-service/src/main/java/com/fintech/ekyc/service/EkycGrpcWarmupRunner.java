package com.fintech.ekyc.service;

import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.ImageSource;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Component;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.util.List;

/**
 * Làm nóng kết nối gRPC Netty HTTP/2, protobuf stubs và Resilience4j trước khi nhận traffic thật,
 * giúp request đầu tiên đạt SLA &lt; 300ms thay vì chịu trễ khởi tạo JVM/kênh.
 */
@Slf4j
@Component
@RequiredArgsConstructor
@ConditionalOnProperty(value = "ekyc.scheduling.enabled", havingValue = "true", matchIfMissing = true)
public class EkycGrpcWarmupRunner {

    private final AiInferencePort aiInference;

    @EventListener(ApplicationReadyEvent.class)
    public void warmUpOnStartup() {
        long t0 = System.currentTimeMillis();
        try {
            aiInference.health();
            byte[] jpeg = minimalJpeg();
            if (jpeg.length > 0) {
                aiInference.checkLiveness("startup-warmup-liv", ImageSource.fromBytes(jpeg), List.of(), List.of(), false);
                aiInference.matchFaceWithReferenceImage(
                        "startup-warmup-match", ImageSource.fromBytes(jpeg), ImageSource.fromBytes(jpeg), List.of(), false);
            }
            log.info("Warm-up gRPC + AI inference hoàn tất trong {} ms", System.currentTimeMillis() - t0);
        } catch (Exception e) {
            log.debug("Bỏ qua warm-up gRPC khi khởi động: {}", e.getMessage());
        }
    }

    private static byte[] minimalJpeg() {
        try {
            BufferedImage img = new BufferedImage(64, 64, BufferedImage.TYPE_INT_RGB);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            ImageIO.write(img, "jpg", out);
            return out.toByteArray();
        } catch (Exception e) {
            return new byte[0];
        }
    }
}
