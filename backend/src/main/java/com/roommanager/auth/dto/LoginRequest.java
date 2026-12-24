package com.roommanager.auth.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record LoginRequest(
        @NotBlank(message = "Email is required")
        @Email(message = "Please enter a valid email address")
        String email,

        @NotBlank(message = "Password is required")
        @Size(max = 72, message = "Invalid password length")
        String password,

        @Size(max = 255, message = "Device info must be at most 255 characters")
        String deviceInfo
) {
    public LoginRequest {
        email = email == null ? null : email.trim();
        deviceInfo = deviceInfo == null ? null : deviceInfo.trim();
    }
}
