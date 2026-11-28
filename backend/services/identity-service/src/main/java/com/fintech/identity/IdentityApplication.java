package com.fintech.identity;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.EnableAsync;

@EnableAsync
@SpringBootApplication
public class IdentityApplication {

    private static final Logger log = LoggerFactory.getLogger(IdentityApplication.class);

    @Value("${ekyc.internal.api.key:}")
    private String ekycInternalApiKey;

    public static void main(String[] args) {
        SpringApplication.run(IdentityApplication.class, args);
    }

    /**
     * Cảnh báo sớm khi khóa nội bộ eKYC chưa cấu hình đúng: các callback
     * duyệt hồ sơ từ ekyc-ai-service (auto-approve/manual-review) sẽ bị 401
     * và khách hàng không thể hoàn tất đăng ký. Không crash để không ảnh hưởng
     * các luồng auth/profile khác, nhưng lỗi phải hiện rõ ở log startup.
     */
    @EventListener(ApplicationReadyEvent.class)
    public void warnOnMissingEkycInternalKey() {
        if (ekycInternalApiKey == null || ekycInternalApiKey.length() < 32) {
            log.error(
                    "ekyc.internal.api.key chưa cấu hình (<32 ký tự) — mọi callback duyệt eKYC "
                    + "từ ekyc-ai-service sẽ bị 401 và khách hàng KHÔNG THỂ hoàn tất đăng ký. "
                    + "Vui lòng đặt biến môi trường EKYC_INTERNAL_API_KEY (openssl rand -hex 32) rồi khởi động lại.");
        }
    }
}
