package com.roommanager.room.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.MemberRole;
import com.roommanager.room.entity.Member;

public record MemberResponse(
        UUID id,
        UUID roomId,
        UUID userId,
        boolean linkedToAccount,
        String name,
        String phone,
        MemberRole role,
        boolean inCookingGroup,
        boolean usesDailyParcel,
        boolean active,
        Instant joinedAt
) {
    public static MemberResponse from(Member member) {
        return new MemberResponse(
                member.getId(),
                member.getRoom().getId(),
                member.getUserId(),
                member.getUserId() != null,
                member.getName(),
                member.getPhone(),
                member.getRole(),
                member.isInCookingGroup(),
                member.isUsesDailyParcel(),
                member.isActive(),
                member.getJoinedAt()
        );
    }
}
