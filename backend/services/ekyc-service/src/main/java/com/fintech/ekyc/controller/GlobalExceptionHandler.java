package com.fintech.ekyc.controller;

import com.fintech.ekyc.crypto.EkycCryptoException;
import com.fintech.ekyc.dto.ApiResponse;
import com.fintech.ekyc.grpc.AiBadInputException;
import com.fintech.ekyc.service.EkycConflictException;
import com.fintech.ekyc.session.EkycRateLimitException;
import com.fintech.ekyc.session.EkycSessionException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

import java.util.Map;

@Slf4j
@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(EkycRateLimitException.class)
    public ResponseEntity<Map<String, Object>> handleRateLimit(EkycRateLimitException ex) {
        return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS)
                .header("Retry-After", String.valueOf(ex.getRetryAfterSeconds()))
                .body(Map.of("detail", "Quá nhiều lần xác thực chưa thành công. Vui lòng chờ rồi thử lại."));
    }

    @ExceptionHandler(EkycSessionException.class)
    public ResponseEntity<Map<String, Object>> handleSession(EkycSessionException ex) {
        HttpStatus status = ex.getMessage() != null && ex.getMessage().contains("không khả dụng")
                ? HttpStatus.SERVICE_UNAVAILABLE
                : HttpStatus.UNAUTHORIZED;
        return ResponseEntity.status(status).body(Map.of("detail", ex.getMessage()));
    }

    @ExceptionHandler({EkycCryptoException.class, AiBadInputException.class, IllegalArgumentException.class})
    public ResponseEntity<Map<String, Object>> handleBadRequest(RuntimeException ex) {
        return ResponseEntity.badRequest().body(Map.of("detail", ex.getMessage()));
    }

    @ExceptionHandler(MissingRequestHeaderException.class)
    public ResponseEntity<Map<String, Object>> handleMissingHeader(MissingRequestHeaderException ex) {
        return ResponseEntity.badRequest().body(Map.of("detail", "Thiếu header bắt buộc: " + ex.getHeaderName()));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<Map<String, Object>> handleValidation(MethodArgumentNotValidException ex) {
        String msg = ex.getBindingResult().getFieldErrors().stream()
                .map(fe -> fe.getField() + ": " + fe.getDefaultMessage())
                .findFirst()
                .orElse("Dữ liệu đầu vào không hợp lệ");
        return ResponseEntity.badRequest().body(Map.of("detail", msg));
    }

    @ExceptionHandler(EkycConflictException.class)
    public ResponseEntity<ApiResponse<Void>> handleConflict(EkycConflictException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(ApiResponse.error("DATA_CONFLICT", ex.getMessage()));
    }

    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<Map<String, Object>> handleResponseStatus(ResponseStatusException ex) {
        return ResponseEntity.status(ex.getStatusCode())
                .body(Map.of("detail", ex.getReason() != null ? ex.getReason() : ex.getMessage()));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<Map<String, Object>> handleGeneral(Exception ex) {
        log.error("Lỗi không mong đợi tại ekyc-service: {}", ex.getMessage());
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(Map.of("detail", "Lỗi nội bộ hệ thống eKYC"));
    }
}
