package com.roommanager.upload.service;

import org.springframework.core.io.Resource;
import org.springframework.web.multipart.MultipartFile;

import com.roommanager.upload.dto.UploadResponse;

public interface StorageService {

    UploadResponse storeProofImage(MultipartFile file);

    LoadedFile loadProofImage(String fileName);

    record LoadedFile(Resource resource, String contentType) {
    }
}
