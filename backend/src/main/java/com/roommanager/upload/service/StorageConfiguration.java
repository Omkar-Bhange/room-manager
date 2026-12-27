package com.roommanager.upload.service;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;

import tools.jackson.databind.ObjectMapper;

@Configuration
public class StorageConfiguration {

    @Bean
    @Primary
    public StorageService storageService(
            @Value("${app.upload.dir:uploads}") String uploadDir,
            @Value("${app.cloudinary.cloud-name:}") String cloudName,
            @Value("${app.cloudinary.api-key:}") String apiKey,
            @Value("${app.cloudinary.api-secret:}") String apiSecret,
            @Value("${app.cloudinary.folder:roomledger}") String folder,
            ObjectMapper objectMapper
    ) {
        boolean hasCloudinary = !cloudName.isBlank() && !apiKey.isBlank() && !apiSecret.isBlank();
        if (hasCloudinary) {
            return new CloudinaryStorageService(cloudName, apiKey, apiSecret, folder, objectMapper);
        }
        return new LocalStorageService(uploadDir);
    }
}
