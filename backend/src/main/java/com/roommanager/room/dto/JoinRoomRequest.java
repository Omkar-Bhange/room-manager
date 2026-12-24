package com.roommanager.room.dto;

import java.util.UUID;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record JoinRoomRequest(
        @NotBlank(message = "Invite code is required")
        @Size(min = 4, max = 16, message = "Invite code must be between 4 and 16 characters")
        String inviteCode,

        UUID claimMemberId,

        Boolean inCookingGroup,

        Boolean usesDailyParcel
) {
    public JoinRoomRequest {
        inviteCode = inviteCode == null ? null : inviteCode.trim().toUpperCase();
    }
}
