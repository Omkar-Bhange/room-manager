package com.roommanager.upload.service;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.UrlResource;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import com.roommanager.common.error.ApiException;
import com.roommanager.upload.dto.UploadResponse;

@Service
public class LocalStorageService implements StorageService {

    private static final long MAX_FILE_BYTES = 5L * 1024 * 1024; // 5 MB
    private static final Pattern SAFE_FILENAME = Pattern.compile("^[a-f0-9-]{36}\\.(jpg|png|webp)$");
    private static final Map<String, String> CONTENT_TYPE_TO_EXT = Map.of(
            "image/jpeg", "jpg",
            "image/png", "png",
            "image/webp", "webp"
    );
    private static final Map<String, String> EXT_TO_CONTENT_TYPE = Map.of(
            "jpg", "image/jpeg",
            "png", "image/png",
            "webp", "image/webp"
    );

    private final Path uploadRoot;

    public LocalStorageService(@Value("${app.upload.dir:uploads}") String uploadDir) {
        this.uploadRoot = Path.of(uploadDir).toAbsolutePath().normalize();
    }

    @Override
    public UploadResponse storeProofImage(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Image file is required");
        }
        if (file.getSize() > MAX_FILE_BYTES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Image file must be 5 MB or smaller");
        }

        String contentType = file.getContentType();
        String ext = contentType == null ? null : CONTENT_TYPE_TO_EXT.get(contentType.toLowerCase());
        if (ext == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Only JPEG, PNG, and WebP proof images are allowed");
        }

        String fileName = UUID.randomUUID() + "." + ext;
        try {
            Files.createDirectories(uploadRoot);
            Path destination = uploadRoot.resolve(fileName).normalize();
            if (!destination.startsWith(uploadRoot)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid file path");
            }
            try (InputStream in = file.getInputStream()) {
                Files.copy(in, destination, StandardCopyOption.REPLACE_EXISTING);
            }
            return new UploadResponse(fileName, "/api/v1/uploads/" + fileName, contentType, file.getSize());
        } catch (IOException ex) {
            throw new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "Failed to store proof image");
        }
    }

    @Override
    public LoadedFile loadProofImage(String fileName) {
        if (fileName == null || !SAFE_FILENAME.matcher(fileName).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid file name");
        }

        Path target = uploadRoot.resolve(fileName).normalize();
        if (!target.startsWith(uploadRoot) || !Files.exists(target)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "Proof image not found");
        }

        try {
            String ext = fileName.substring(fileName.lastIndexOf('.') + 1);
            String contentType = EXT_TO_CONTENT_TYPE.getOrDefault(ext, "application/octet-stream");
            return new LoadedFile(new UrlResource(target.toUri()), contentType);
        } catch (IOException ex) {
            throw new ApiException(HttpStatus.INTERNAL_SERVER_ERROR, "Failed to read proof image");
        }
    }
}
