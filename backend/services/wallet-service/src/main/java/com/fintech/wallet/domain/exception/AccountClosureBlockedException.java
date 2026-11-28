package com.fintech.wallet.domain.exception;

public class AccountClosureBlockedException extends RuntimeException {
    public AccountClosureBlockedException(String message) {
        super(message);
    }
}
