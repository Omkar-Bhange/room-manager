package com.roommanager.ledger.history.dto;

import java.time.Instant;
import java.util.UUID;

public record LedgerTimelineItem(
        UUID id,
        String entryType,
        String title,
        String categoryOrSubType,
        UUID memberId,
        String memberName,
        long amountPaise,
        long signedEffectPaise,
        String status,
        String note,
        String proofUrl,
        Instant occurredAt
) {
}
