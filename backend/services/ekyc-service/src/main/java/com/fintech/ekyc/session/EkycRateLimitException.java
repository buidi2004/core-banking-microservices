package com.fintech.ekyc.session;

import lombok.Getter;

@Getter
public class EkycRateLimitException extends EkycSessionException {
    private final int retryAfterSeconds;

    public EkycRateLimitException(int retryAfterSeconds) {
        super("Thử lại sau " + Math.max(1, retryAfterSeconds) + " giây");
        this.retryAfterSeconds = Math.max(1, retryAfterSeconds);
    }
}
