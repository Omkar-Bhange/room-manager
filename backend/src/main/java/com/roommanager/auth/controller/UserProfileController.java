package com.roommanager.auth.controller;

import java.util.Map;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.dto.ChangePasswordRequest;
import com.roommanager.auth.dto.UpdateProfileRequest;
import com.roommanager.auth.dto.UserProfileResponse;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.auth.service.UserProfileService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/users/me")
public class UserProfileController {

    private final UserProfileService userProfileService;

    public UserProfileController(UserProfileService userProfileService) {
        this.userProfileService = userProfileService;
    }

    @PatchMapping
    public ResponseEntity<UserProfileResponse> updateProfile(
            @Valid @RequestBody UpdateProfileRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(userProfileService.updateProfile(currentUser.id(), request));
    }

    @PostMapping("/change-password")
    public ResponseEntity<Map<String, String>> changePassword(
            @Valid @RequestBody ChangePasswordRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        userProfileService.changePassword(currentUser.id(), request);
        return ResponseEntity.ok(Map.of("message", "Password updated successfully. Please sign in again on other devices."));
    }
}
