package com.roommanager.auth.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.auth.entity.User;

public record UserProfileResponse(
        UUID id,
        String name,
        String email,
        String phone,
        String avatarUrl,
        boolean active,
        Instant lastLoginAt,
        Instant createdAt
) {
    public static UserProfileResponse from(User user) {
        return new UserProfileResponse(
                user.getId(),
                user.getName(),
                user.getEmail(),
                user.getPhone(),
                user.getAvatarUrl(),
                user.isActive(),
                user.getLastLoginAt(),
                user.getCreatedAt()
        );
    }
}
