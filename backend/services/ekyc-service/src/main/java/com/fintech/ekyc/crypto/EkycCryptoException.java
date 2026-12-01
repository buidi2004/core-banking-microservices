package com.fintech.ekyc.crypto;

public class EkycCryptoException extends RuntimeException {
    public EkycCryptoException(String message) {
        super(message);
    }

    public EkycCryptoException(String message, Throwable cause) {
        super(message, cause);
    }
}
