package com.roommanager.ledger.balance.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.MemberRole;

public record MemberLedgerDetailResponse(
        UUID memberId,
        String name,
        String phone,
        String avatarUrl,
        MemberRole role,
        boolean inCookingGroup,
        boolean usesDailyParcel,
        MemberLedgerSummary summary,
        List<MemberWeekSummary> weeklyCooking,
        List<MemberMonthBucketSummary> monthlyBreakdown,
        List<MemberStatementItem> entries
) {
    public record MemberWeekSummary(
            String weekLabel,
            LocalDate weekStart,
            LocalDate weekEnd,
            long chargedPaise,
            long outOfPocketCreditPaise,
            long netWeekPaise,
            int itemCount
    ) {
    }

    public record MemberMonthBucketSummary(
            String billingMonth,
            String monthLabel,
            AccountBucket bucket,
            String bucketLabel,
            long openingPaise,
            long chargesPaise,
            long verifiedPaymentsPaise,
            long verifiedRefundsPaise,
            long transfersOutPaise,
            long transfersInPaise,
            long netPaise,
            boolean isAdvanceMonth
    ) {
    }

    public record MemberStatementItem(
            UUID id,
            String entryType,
            String category,
            String billingMonth,
            String monthLabel,
            boolean isAdvance,
            String title,
            long totalBillPaise,
            long memberSharePaise,
            long signedEffectPaise,
            int splitCount,
            String status,
            String note,
            String proofUrl,
            LocalDate date,
            Instant occurredAt,
            Long balanceBeforePaise,
            Long balanceAfterPaise,
            String runningBalanceSummary
    ) {
    }
}
