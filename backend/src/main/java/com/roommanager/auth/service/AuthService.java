package com.roommanager.auth.service;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import com.roommanager.auth.dto.AuthResponse;
import com.roommanager.auth.dto.LoginRequest;
import com.roommanager.auth.dto.RefreshTokenRequest;
import com.roommanager.auth.dto.RegisterRequest;
import com.roommanager.auth.dto.UserProfileResponse;
import com.roommanager.auth.entity.RefreshToken;
import com.roommanager.auth.entity.User;
import com.roommanager.auth.repository.RefreshTokenRepository;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.auth.security.JwtService;
import com.roommanager.common.error.ApiException;

@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final String INVALID_CREDENTIALS_MSG = "Invalid email or password";
    private static final String INVALID_REFRESH_MSG = "Invalid or expired refresh token";

    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthService(
            UserRepository userRepository,
            RefreshTokenRepository refreshTokenRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService
    ) {
        this.userRepository = userRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @Transactional
    public AuthResponse register(RegisterRequest request, String deviceInfo) {
        String email = normalizeEmail(request.email());
        if (userRepository.existsByEmail(email)) {
            throw new ApiException(HttpStatus.CONFLICT, "An account with this email already exists");
        }

        String phone = normalizeOptional(request.phone());
        User user = User.builder()
                .name(request.name().trim())
                .email(email)
                .phone(phone)
                .passwordHash(passwordEncoder.encode(request.password()))
                .active(true)
                .lastLoginAt(Instant.now())
                .build();

        user = userRepository.save(user);
        return issueTokenPair(user, UUID.randomUUID(), normalizeOptional(deviceInfo), Instant.now());
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String email = normalizeEmail(request.email());
        User user = userRepository.findByEmail(email)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, INVALID_CREDENTIALS_MSG));

        if (!user.isActive() || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, INVALID_CREDENTIALS_MSG);
        }

        Instant now = Instant.now();
        user.setLastLoginAt(now);
        userRepository.save(user);

        return issueTokenPair(user, UUID.randomUUID(), normalizeOptional(request.deviceInfo()), now);
    }

    @Transactional(noRollbackFor = ApiException.class)
    public AuthResponse refresh(RefreshTokenRequest request) {
        String rawToken = request.refreshToken().trim();
        String tokenHash = jwtService.hashRefreshToken(rawToken);
        Instant now = Instant.now();

        RefreshToken existing = refreshTokenRepository.findByTokenHashWithUser(tokenHash)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, INVALID_REFRESH_MSG));

        if (existing.isRevoked()) {
            // Reuse of a rotated/revoked refresh token indicates potential theft: revoke entire family.
            refreshTokenRepository.revokeActiveByFamilyId(existing.getFamilyId(), now);
            log.warn("Refresh token reuse detected for userId={} familyId={}",
                    existing.getUser().getId(), existing.getFamilyId());
            throw new ApiException(HttpStatus.UNAUTHORIZED, INVALID_REFRESH_MSG);
        }

        if (existing.isExpired(now) || !existing.getUser().isActive()) {
            existing.setRevokedAt(now);
            refreshTokenRepository.save(existing);
            throw new ApiException(HttpStatus.UNAUTHORIZED, INVALID_REFRESH_MSG);
        }

        String nextRawToken = jwtService.generateOpaqueRefreshToken();
        String nextTokenHash = jwtService.hashRefreshToken(nextRawToken);

        existing.setRevokedAt(now);
        existing.setReplacedByTokenHash(nextTokenHash);
        refreshTokenRepository.save(existing);

        RefreshToken replacement = RefreshToken.builder()
                .user(existing.getUser())
                .familyId(existing.getFamilyId())
                .tokenHash(nextTokenHash)
                .expiresAt(now.plus(jwtService.getRefreshTokenTtlDays(), ChronoUnit.DAYS))
                .deviceInfo(existing.getDeviceInfo())
                .build();
        refreshTokenRepository.save(replacement);

        String accessToken = jwtService.generateAccessToken(existing.getUser(), now);
        return AuthResponse.bearer(
                accessToken,
                jwtService.getAccessTokenTtlSeconds(),
                nextRawToken,
                UserProfileResponse.from(existing.getUser())
        );
    }

    @Transactional
    public void logout(RefreshTokenRequest request) {
        String tokenHash = jwtService.hashRefreshToken(request.refreshToken().trim());
        Instant now = Instant.now();
        refreshTokenRepository.findByTokenHashWithUser(tokenHash).ifPresent(token -> {
            if (!token.isRevoked()) {
                token.setRevokedAt(now);
                refreshTokenRepository.save(token);
            }
        });
    }

    @Transactional
    public void logoutAll(UUID userId) {
        refreshTokenRepository.revokeActiveByUserId(userId, Instant.now());
    }

    @Transactional(readOnly = true)
    public UserProfileResponse getCurrentUser(UUID userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "User not found"));
        return UserProfileResponse.from(user);
    }

    private AuthResponse issueTokenPair(User user, UUID familyId, String deviceInfo, Instant now) {
        String rawRefreshToken = jwtService.generateOpaqueRefreshToken();
        String refreshTokenHash = jwtService.hashRefreshToken(rawRefreshToken);

        RefreshToken tokenEntity = RefreshToken.builder()
                .user(user)
                .familyId(familyId)
                .tokenHash(refreshTokenHash)
                .expiresAt(now.plus(jwtService.getRefreshTokenTtlDays(), ChronoUnit.DAYS))
                .deviceInfo(deviceInfo)
                .build();
        refreshTokenRepository.save(tokenEntity);

        String accessToken = jwtService.generateAccessToken(user, now);
        return AuthResponse.bearer(
                accessToken,
                jwtService.getAccessTokenTtlSeconds(),
                rawRefreshToken,
                UserProfileResponse.from(user)
        );
    }

    private static String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static String normalizeOptional(String value) {
        if (!StringUtils.hasText(value)) {
            return null;
        }
        return value.trim();
    }
}
