package com.roommanager.auth.dto;

public record AuthResponse(
        String accessToken,
        String tokenType,
        long expiresInSeconds,
        String refreshToken,
        UserProfileResponse user
) {
    public static AuthResponse bearer(String accessToken, long expiresInSeconds, String refreshToken, UserProfileResponse user) {
        return new AuthResponse(accessToken, "Bearer", expiresInSeconds, refreshToken, user);
    }
}
