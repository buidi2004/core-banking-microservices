package com.fintech.identity.config;

import lombok.extern.slf4j.Slf4j;
import org.springframework.aop.interceptor.AsyncUncaughtExceptionHandler;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.AsyncConfigurer;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

import java.util.concurrent.Executor;
import java.util.concurrent.ThreadPoolExecutor;

/**
 * Thread pool riêng cho gửi email OTP bất đồng bộ để tránh block Tomcat request thread
 * và giới hạn tài nguyên trong container bộ nhớ thấp.
 */
@Slf4j
@Configuration
public class AsyncMailConfig implements AsyncConfigurer {

    public static final String OTP_MAIL_EXECUTOR = "otpMailTaskExecutor";

    @Bean(name = OTP_MAIL_EXECUTOR)
    public ThreadPoolTaskExecutor otpMailTaskExecutor() {
        ThreadPoolTaskExecutor executor = new ThreadPoolTaskExecutor();
        executor.setCorePoolSize(2);
        executor.setMaxPoolSize(6);
        executor.setQueueCapacity(200);
        executor.setKeepAliveSeconds(60);
        executor.setAllowCoreThreadTimeOut(true);
        executor.setThreadNamePrefix("otp-mail-");
        executor.setWaitForTasksToCompleteOnShutdown(true);
        executor.setAwaitTerminationSeconds(10);
        executor.setRejectedExecutionHandler(new ThreadPoolExecutor.CallerRunsPolicy());
        executor.initialize();
        return executor;
    }

    @Override
    public Executor getAsyncExecutor() {
        return otpMailTaskExecutor();
    }

    @Override
    public AsyncUncaughtExceptionHandler getAsyncUncaughtExceptionHandler() {
        return (ex, method, params) ->
                log.error("[AsyncMail] Lỗi bất đồng bộ tại {}: {}", method.getName(), ex.getMessage(), ex);
    }
}
