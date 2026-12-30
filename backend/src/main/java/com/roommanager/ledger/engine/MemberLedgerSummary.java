package com.roommanager.ledger.engine;

import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.model.BalanceStatus;

/**
 * Computed immutable balance snapshot for a single room member.
 * All values are integer paise.
 */
public record MemberLedgerSummary(
        UUID memberId,
        long openingBalancePaise,
        long rentChargesPaise,
        long electricityChargesPaise,
        long cookingChargesPaise,
        long parcelChargesPaise,
        long otherChargesPaise,
        long totalChargedPaise,
        long verifiedPaymentsPaise,
        long pendingPaymentsPaise,
        long verifiedRefundsPaise,
        long pendingRefundsPaise,
        long transfersOutPaise,
        long transfersInPaise,
        long netBalancePaise,
        long amountDuePaise,
        long advanceCreditPaise,
        long totalBucketDuePaise,
        long totalBucketAdvancePaise,
        BalanceStatus balanceStatus,
        List<BucketBalanceSummary> bucketBalances
) {
}
