package com.roommanager.notification.controller;

import java.util.Locale;
import java.util.Map;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.notification.entity.DeviceToken;
import com.roommanager.notification.repository.DeviceTokenRepository;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

@RestController
@RequestMapping("/api/v1/devices")
public class DeviceTokenController {

    private final DeviceTokenRepository deviceTokenRepository;

    public DeviceTokenController(DeviceTokenRepository deviceTokenRepository) {
        this.deviceTokenRepository = deviceTokenRepository;
    }

    @PostMapping("/register")
    @Transactional
    public ResponseEntity<Map<String, String>> register(
            @Valid @RequestBody RegisterDeviceRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        String platform = request.platform().trim().toUpperCase(Locale.ROOT);
        if (!"ANDROID".equals(platform) && !"IOS".equals(platform) && !"WEB".equals(platform)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Platform must be ANDROID, IOS, or WEB");
        }

        String token = request.fcmToken().trim();
        DeviceToken existing = deviceTokenRepository.findByFcmToken(token).orElse(null);
        if (existing != null) {
            existing.setUserId(currentUser.id());
            existing.setPlatform(platform);
            deviceTokenRepository.save(existing);
        } else {
            deviceTokenRepository.save(DeviceToken.builder()
                    .userId(currentUser.id())
                    .fcmToken(token)
                    .platform(platform)
                    .build());
        }
        return ResponseEntity.ok(Map.of("message", "Device registered for push notifications"));
    }

    @DeleteMapping
    @Transactional
    public ResponseEntity<Map<String, String>> unregister(@Valid @RequestBody UnregisterDeviceRequest request) {
        deviceTokenRepository.deleteByFcmToken(request.fcmToken().trim());
        return ResponseEntity.ok(Map.of("message", "Device unregistered"));
    }

    public record RegisterDeviceRequest(
            @NotBlank(message = "FCM token is required")
            @Size(max = 512)
            String fcmToken,
            @NotBlank(message = "Platform is required")
            String platform
    ) {
    }

    public record UnregisterDeviceRequest(
            @NotBlank(message = "FCM token is required")
            String fcmToken
    ) {
    }
}
