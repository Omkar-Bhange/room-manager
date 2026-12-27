package com.roommanager.board.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public record NoticeResponse(
        UUID id,
        UUID authorMemberId,
        String authorName,
        String message,
        Instant createdAt,
        Instant expiresAt,
        boolean canDelete
) {
    public record PollResponse(
            UUID id,
            UUID createdByMemberId,
            String createdByName,
            String question,
            boolean allowMultiple,
            boolean closed,
            Instant expiresAt,
            Instant createdAt,
            int totalVotes,
            List<UUID> myVotedOptionIds,
            List<PollOptionDto> options
    ) {
    }

    public record PollOptionDto(
            UUID id,
            String text,
            int voteCount,
            List<String> voterNames
    ) {
    }
}
