package com.roommanager.room.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.model.MemberRole;

public record RoomDetailResponse(
        UUID id,
        String name,
        String currency,
        long monthlyRentPaise,
        short rentDueDay,
        Long defaultParcelRatePaise,
        UUID managerUserId,
        String inviteCode,
        UUID myMemberId,
        MemberRole myRole,
        List<MemberResponse> members,
        Instant createdAt
) {
}
