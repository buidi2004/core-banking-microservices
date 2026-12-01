package com.fintech.ekyc.grpc;

public class AiBadInputException extends RuntimeException {
    public AiBadInputException(String message) {
        super(message);
    }

    public AiBadInputException(String message, Throwable cause) {
        super(message, cause);
    }
}
