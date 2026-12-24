package com.roommanager.room.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.MemberRole;

public record RoomSummaryResponse(
        UUID roomId,
        String name,
        String currency,
        long monthlyRentPaise,
        short rentDueDay,
        Long defaultParcelRatePaise,
        UUID myMemberId,
        MemberRole myRole,
        String inviteCode,
        Instant joinedAt
) {
}
