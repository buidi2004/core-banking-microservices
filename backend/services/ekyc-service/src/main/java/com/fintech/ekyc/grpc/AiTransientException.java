package com.fintech.ekyc.grpc;

public class AiTransientException extends RuntimeException {
    public AiTransientException(String message) {
        super(message);
    }

    public AiTransientException(String message, Throwable cause) {
        super(message, cause);
    }
}
