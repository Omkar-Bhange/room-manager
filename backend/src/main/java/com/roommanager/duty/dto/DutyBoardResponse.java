package com.roommanager.duty.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record DutyBoardResponse(
        String dutyType,
        String scheduleLabel,
        LocalDate nextDueDate,
        QueueMemberDto currentTurn,
        List<QueueMemberDto> queue,
        List<DutyLogDto> recentLogs
) {
    public record QueueMemberDto(
            UUID memberId,
            String name,
            String phone,
            int position
    ) {
    }

    public record DutyLogDto(
            UUID id,
            String scheduledMemberName,
            String actualMemberName,
            LocalDate dutyDate,
            String status,
            String note,
            Instant createdAt
    ) {
    }
}
