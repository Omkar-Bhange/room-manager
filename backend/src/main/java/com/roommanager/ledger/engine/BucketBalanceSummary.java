package com.roommanager.ledger.engine;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BalanceStatus;

/**
 * Computed immutable balance snapshot for one category wallet of a room member.
 * Formula:
 *   net = opening + charges - verifiedPayments + verifiedRefunds + transfersOut - transfersIn
 * Positive (+) = owes in this bucket; Zero = settled; Negative (-) = advance credit in this bucket.
 */
public record BucketBalanceSummary(
        AccountBucket bucket,
        String label,
        long openingBalancePaise,
        long chargesPaise,
        long verifiedPaymentsPaise,
        long pendingPaymentsPaise,
        long verifiedRefundsPaise,
        long pendingRefundsPaise,
        long transfersOutPaise,
        long transfersInPaise,
        long netBalancePaise,
        long amountDuePaise,
        long advanceCreditPaise,
        BalanceStatus balanceStatus
) {
}
