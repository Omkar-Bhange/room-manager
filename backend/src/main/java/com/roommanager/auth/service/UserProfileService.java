package com.roommanager.auth.service;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import com.roommanager.auth.dto.ChangePasswordRequest;
import com.roommanager.auth.dto.UpdateProfileRequest;
import com.roommanager.auth.dto.UserProfileResponse;
import com.roommanager.auth.entity.User;
import com.roommanager.auth.repository.RefreshTokenRepository;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.common.error.ApiException;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;

@Service
public class UserProfileService {

    private final UserRepository userRepository;
    private final MemberRepository memberRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;

    public UserProfileService(
            UserRepository userRepository,
            MemberRepository memberRepository,
            RefreshTokenRepository refreshTokenRepository,
            PasswordEncoder passwordEncoder
    ) {
        this.userRepository = userRepository;
        this.memberRepository = memberRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
    }

    @Transactional
    public UserProfileResponse updateProfile(UUID userId, UpdateProfileRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "User not found"));

        if (request.name() != null) {
            user.setName(request.name());
        }
        if (request.phone() != null) {
            user.setPhone(StringUtils.hasText(request.phone()) ? request.phone() : null);
        }
        if (request.avatarUrl() != null) {
            user.setAvatarUrl(request.avatarUrl());
        }
        user = userRepository.save(user);

        // Keep linked room member display name & phone in sync for WhatsApp links!
        List<Member> memberships = memberRepository.findByUserIdAndActiveTrue(userId);
        for (Member m : memberships) {
            if (request.name() != null) {
                m.setName(user.getName());
            }
            if (request.phone() != null) {
                m.setPhone(user.getPhone());
            }
        }
        if (!memberships.isEmpty()) {
            memberRepository.saveAll(memberships);
        }

        return UserProfileResponse.from(user);
    }

    @Transactional
    public void changePassword(UUID userId, ChangePasswordRequest request) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "User not found"));

        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Current password is incorrect");
        }
        if (passwordEncoder.matches(request.newPassword(), user.getPasswordHash())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "New password must be different from current password");
        }

        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);

        // Security hygiene: revoke all existing refresh sessions on password change.
        refreshTokenRepository.revokeActiveByUserId(userId, java.time.Instant.now());
    }
}
