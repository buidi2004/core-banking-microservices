package com.fintech.ekyc.storage;

import com.fintech.ekyc.config.EkycProperties;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.HexFormat;
import java.util.Map;
import java.util.TreeMap;
import java.util.concurrent.ConcurrentHashMap;

/**
 * MinIO / S3 Storage Adapter sử dụng AWS Signature v4 thuần JDK HttpClient
 * (không kéo thêm dependency OkHttp/Guava xung đột với gRPC Netty).
 * Bật SSE-S3 header khi upload và hỗ trợ in-memory fallback khi storage.enabled=false (test).
 */
@Slf4j
@Component
public class MinioS3StorageAdapter implements MediaStoragePort {

    private static final DateTimeFormatter AMZ_DATE_FMT = DateTimeFormatter.ofPattern("yyyyMMdd'T'HHmmss'Z'")
            .withZone(ZoneOffset.UTC);
    private static final DateTimeFormatter DATE_STAMP_FMT = DateTimeFormatter.ofPattern("yyyyMMdd")
            .withZone(ZoneOffset.UTC);

    private final EkycProperties properties;
    private final HttpClient httpClient;
    private final Map<String, byte[]> inMemoryFallback = new ConcurrentHashMap<>();
    private volatile boolean bucketEnsured = false;
    private volatile boolean sseSupported = true;

    public MinioS3StorageAdapter(EkycProperties properties) {
        this.properties = properties;
        this.httpClient = HttpClient.newBuilder()
                .connectTimeout(Duration.ofSeconds(3))
                .build();
    }

    @Override
    public StoredObject putObject(String objectKey, byte[] content, String contentType) {
        String sha = sha256Hex(content);
        if (!properties.getStorage().isEnabled()) {
            inMemoryFallback.put(objectKey, content);
            return new StoredObject(objectKey, sha, content.length);
        }
        try {
            ensureBucketIfNeeded();
            EkycProperties.Storage cfg = properties.getStorage();
            String path = "/" + cfg.getBucket() + "/" + stripLeadingSlash(objectKey);
            URI uri = URI.create(stripTrailingSlash(cfg.getEndpoint()) + path);

            HttpResponse<byte[]> resp = sendPut(uri, path, content, contentType, sha, cfg, sseSupported);
            if (resp.statusCode() == 501 && sseSupported) {
                sseSupported = false;
                log.info("MinIO chưa cấu hình KMS/SSE-S3 (HTTP 501), tự động lưu object không gắn header SSE-S3");
                resp = sendPut(uri, path, content, contentType, sha, cfg, false);
            }
            if (resp.statusCode() < 200 || resp.statusCode() >= 300) {
                throw new IllegalStateException("MinIO PutObject lỗi HTTP " + resp.statusCode());
            }
            return new StoredObject(objectKey, sha, content.length);
        } catch (Exception e) {
            throw new IllegalStateException("Không thể lưu ảnh eKYC lên MinIO/S3: " + e.getMessage(), e);
        }
    }

    private HttpResponse<byte[]> sendPut(
            URI uri,
            String path,
            byte[] content,
            String contentType,
            String sha,
            EkycProperties.Storage cfg,
            boolean withSse) throws Exception {
        Instant now = Instant.now();
        String amzDate = AMZ_DATE_FMT.format(now);
        String dateStamp = DATE_STAMP_FMT.format(now);
        String host = authority(uri);

        Map<String, String> headers = new TreeMap<>();
        headers.put("host", host);
        headers.put("x-amz-content-sha256", sha);
        headers.put("x-amz-date", amzDate);
        if (withSse) {
            headers.put("x-amz-server-side-encryption", "AES256");
        }

        String authHeader = buildAuthHeader("PUT", path, "", headers, sha, dateStamp, amzDate, cfg);
        HttpRequest.Builder reqBuilder = HttpRequest.newBuilder(uri)
                .timeout(Duration.ofSeconds(5))
                .header("Content-Type", contentType != null ? contentType : "application/octet-stream")
                .header("x-amz-content-sha256", sha)
                .header("x-amz-date", amzDate);
        if (withSse) {
            reqBuilder.header("x-amz-server-side-encryption", "AES256");
        }
        reqBuilder.header("Authorization", authHeader)
                .PUT(HttpRequest.BodyPublishers.ofByteArray(content));
        return httpClient.send(reqBuilder.build(), HttpResponse.BodyHandlers.ofByteArray());
    }

    @Override
    public byte[] getObject(String objectKey) {
        if (!properties.getStorage().isEnabled()) {
            byte[] data = inMemoryFallback.get(objectKey);
            if (data == null) {
                throw new IllegalStateException("Không tìm thấy object: " + objectKey);
            }
            return data;
        }
        try {
            EkycProperties.Storage cfg = properties.getStorage();
            String path = "/" + cfg.getBucket() + "/" + stripLeadingSlash(objectKey);
            URI uri = URI.create(stripTrailingSlash(cfg.getEndpoint()) + path);
            Instant now = Instant.now();
            String amzDate = AMZ_DATE_FMT.format(now);
            String dateStamp = DATE_STAMP_FMT.format(now);
            String emptySha = sha256Hex(new byte[0]);

            Map<String, String> headers = new TreeMap<>();
            headers.put("host", authority(uri));
            headers.put("x-amz-content-sha256", emptySha);
            headers.put("x-amz-date", amzDate);

            String authHeader = buildAuthHeader("GET", path, "", headers, emptySha, dateStamp, amzDate, cfg);
            HttpRequest req = HttpRequest.newBuilder(uri)
                    .timeout(Duration.ofSeconds(5))
                    .header("x-amz-content-sha256", emptySha)
                    .header("x-amz-date", amzDate)
                    .header("Authorization", authHeader)
                    .GET()
                    .build();
            HttpResponse<byte[]> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofByteArray());
            if (resp.statusCode() != 200) {
                throw new IllegalStateException("MinIO GetObject lỗi HTTP " + resp.statusCode());
            }
            return resp.body();
        } catch (Exception e) {
            throw new IllegalStateException("Không thể tải ảnh từ MinIO/S3: " + e.getMessage(), e);
        }
    }

    @Override
    public String generatePresignedGetUrl(String objectKey, int ttlSeconds) {
        EkycProperties.Storage cfg = properties.getStorage();
        String path = "/" + cfg.getBucket() + "/" + stripLeadingSlash(objectKey);
        URI baseUri = URI.create(stripTrailingSlash(cfg.getEndpoint()) + path);
        Instant now = Instant.now();
        String amzDate = AMZ_DATE_FMT.format(now);
        String dateStamp = DATE_STAMP_FMT.format(now);
        String credentialScope = dateStamp + "/" + cfg.getRegion() + "/s3/aws4_request";
        String credential = cfg.getAccessKey() + "/" + credentialScope;

        Map<String, String> query = new TreeMap<>();
        query.put("X-Amz-Algorithm", "AWS4-HMAC-SHA256");
        query.put("X-Amz-Credential", credential);
        query.put("X-Amz-Date", amzDate);
        query.put("X-Amz-Expires", String.valueOf(Math.max(10, ttlSeconds)));
        query.put("X-Amz-SignedHeaders", "host");

        String canonicalQuery = buildCanonicalQuery(query);
        String canonicalRequest = "GET\n"
                + path + "\n"
                + canonicalQuery + "\n"
                + "host:" + authority(baseUri) + "\n\n"
                + "host\n"
                + "UNSIGNED-PAYLOAD";

        String stringToSign = "AWS4-HMAC-SHA256\n"
                + amzDate + "\n"
                + credentialScope + "\n"
                + sha256Hex(canonicalRequest.getBytes(StandardCharsets.UTF_8));

        byte[] signingKey = getSignatureKey(cfg.getSecretKey(), dateStamp, cfg.getRegion(), "s3");
        String signature = HexFormat.of().formatHex(hmacSha256(signingKey, stringToSign));

        return baseUri + "?" + canonicalQuery + "&X-Amz-Signature=" + signature;
    }

    private void ensureBucketIfNeeded() {
        if (bucketEnsured) return;
        synchronized (this) {
            if (bucketEnsured) return;
            try {
                EkycProperties.Storage cfg = properties.getStorage();
                String path = "/" + cfg.getBucket();
                URI uri = URI.create(stripTrailingSlash(cfg.getEndpoint()) + path);
                Instant now = Instant.now();
                String amzDate = AMZ_DATE_FMT.format(now);
                String dateStamp = DATE_STAMP_FMT.format(now);
                String emptySha = sha256Hex(new byte[0]);
                Map<String, String> headers = new TreeMap<>();
                headers.put("host", authority(uri));
                headers.put("x-amz-content-sha256", emptySha);
                headers.put("x-amz-date", amzDate);
                String auth = buildAuthHeader("PUT", path, "", headers, emptySha, dateStamp, amzDate, cfg);
                HttpRequest req = HttpRequest.newBuilder(uri)
                        .timeout(Duration.ofSeconds(3))
                        .header("x-amz-content-sha256", emptySha)
                        .header("x-amz-date", amzDate)
                        .header("Authorization", auth)
                        .PUT(HttpRequest.BodyPublishers.noBody())
                        .build();
                HttpResponse<Void> resp = httpClient.send(req, HttpResponse.BodyHandlers.discarding());
                if (resp.statusCode() == 200 || resp.statusCode() == 409) {
                    bucketEnsured = true;
                }
            } catch (Exception e) {
                log.debug("Auto-create MinIO bucket skipped: {}", e.getMessage());
            }
        }
    }

    private static String buildAuthHeader(
            String method,
            String canonicalUri,
            String canonicalQuery,
            Map<String, String> headers,
            String payloadSha256,
            String dateStamp,
            String amzDate,
            EkycProperties.Storage cfg) {
        StringBuilder canonicalHeaders = new StringBuilder();
        StringBuilder signedHeaders = new StringBuilder();
        for (Map.Entry<String, String> e : headers.entrySet()) {
            canonicalHeaders.append(e.getKey()).append(":").append(e.getValue().trim()).append("\n");
            if (!signedHeaders.isEmpty()) signedHeaders.append(";");
            signedHeaders.append(e.getKey());
        }
        String canonicalRequest = method + "\n"
                + canonicalUri + "\n"
                + canonicalQuery + "\n"
                + canonicalHeaders + "\n"
                + signedHeaders + "\n"
                + payloadSha256;
        String credentialScope = dateStamp + "/" + cfg.getRegion() + "/s3/aws4_request";
        String stringToSign = "AWS4-HMAC-SHA256\n"
                + amzDate + "\n"
                + credentialScope + "\n"
                + sha256Hex(canonicalRequest.getBytes(StandardCharsets.UTF_8));
        byte[] signingKey = getSignatureKey(cfg.getSecretKey(), dateStamp, cfg.getRegion(), "s3");
        String signature = HexFormat.of().formatHex(hmacSha256(signingKey, stringToSign));
        return "AWS4-HMAC-SHA256 Credential=" + cfg.getAccessKey() + "/" + credentialScope
                + ", SignedHeaders=" + signedHeaders
                + ", Signature=" + signature;
    }

    private static String buildCanonicalQuery(Map<String, String> query) {
        StringBuilder sb = new StringBuilder();
        for (Map.Entry<String, String> e : query.entrySet()) {
            if (!sb.isEmpty()) sb.append("&");
            sb.append(urlEncode(e.getKey())).append("=").append(urlEncode(e.getValue()));
        }
        return sb.toString();
    }

    private static String urlEncode(String s) {
        return URLEncoder.encode(s, StandardCharsets.UTF_8)
                .replace("+", "%20")
                .replace("*", "%2A")
                .replace("%7E", "~");
    }

    private static byte[] getSignatureKey(String key, String dateStamp, String region, String service) {
        byte[] kSecret = ("AWS4" + key).getBytes(StandardCharsets.UTF_8);
        byte[] kDate = hmacSha256(kSecret, dateStamp);
        byte[] kRegion = hmacSha256(kDate, region);
        byte[] kService = hmacSha256(kRegion, service);
        return hmacSha256(kService, "aws4_request");
    }

    private static byte[] hmacSha256(byte[] key, String data) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key, "HmacSHA256"));
            return mac.doFinal(data.getBytes(StandardCharsets.UTF_8));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    public static String sha256Hex(byte[] data) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(data));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private static String authority(URI uri) {
        return uri.getPort() > 0 ? uri.getHost() + ":" + uri.getPort() : uri.getHost();
    }

    private static String stripTrailingSlash(String s) {
        return s.endsWith("/") ? s.substring(0, s.length() - 1) : s;
    }

    private static String stripLeadingSlash(String s) {
        return s.startsWith("/") ? s.substring(1) : s;
    }
}
