package com.fintech.ekyc.service;

/**
 * Ngoại lệ xung đột dữ liệu nghiệp vụ eKYC (HTTP 409 DATA_CONFLICT).
 */
public class EkycConflictException extends RuntimeException {

    public EkycConflictException(String message) {
        super(message);
    }
}
