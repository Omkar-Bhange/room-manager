package com.roommanager.ledger.balance.dto;

import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.MemberRole;

public record MemberBalanceResponse(
        UUID memberId,
        String name,
        String phone,
        String avatarUrl,
        MemberRole role,
        boolean inCookingGroup,
        boolean usesDailyParcel,
        boolean active,
        MemberLedgerSummary summary,
        List<BucketMonthTag> bucketMonthHighlights
) {
    public record BucketMonthTag(
            AccountBucket bucket,
            String bucketLabel,
            String billingMonth,
            String monthLabel,
            long netPaise,
            boolean isAdvanceMonth
    ) {
    }
}
