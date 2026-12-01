package com.fintech.ekyc.storage;

public interface MediaStoragePort {

    StoredObject putObject(String objectKey, byte[] content, String contentType);

    byte[] getObject(String objectKey);

    String generatePresignedGetUrl(String objectKey, int ttlSeconds);

    record StoredObject(String objectKey, String sha256Hex, long sizeBytes) {}
}
