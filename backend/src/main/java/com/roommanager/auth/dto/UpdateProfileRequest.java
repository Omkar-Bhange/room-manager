package com.roommanager.auth.dto;

import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record UpdateProfileRequest(
        @Size(min = 2, max = 100, message = "Name must be between 2 and 100 characters")
        String name,

        @Pattern(regexp = "^$|^[+]?[0-9\\s-]{7,20}$", message = "Please enter a valid phone number")
        String phone,

        @Size(max = 2000, message = "Avatar URL is too long")
        String avatarUrl
) {
    public UpdateProfileRequest {
        name = name == null ? null : name.trim();
        phone = phone == null ? null : phone.trim();
        avatarUrl = avatarUrl == null || avatarUrl.isBlank() ? null : avatarUrl.trim();
    }
}
