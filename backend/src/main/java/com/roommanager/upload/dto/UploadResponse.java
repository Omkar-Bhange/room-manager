package com.roommanager.upload.dto;

public record UploadResponse(
        String fileName,
        String url,
        String contentType,
        long sizeBytes
) {
}
