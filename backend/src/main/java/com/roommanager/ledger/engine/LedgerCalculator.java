package com.roommanager.ledger.engine;

import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BalanceStatus;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.TransferStatus;

/**
 * Pure ledger calculation engine supporting independent category wallets.
 * Per bucket formula:
 *   Net_b = Opening_b + ActiveCharges_b - VerifiedPayments_b + VerifiedRefunds_b + TransfersOut_b - TransfersIn_b
 *
 * Sign convention:
 *   Positive (+) -> Member owes Manager in that bucket
 *   Zero     (0) -> Settled
 *   Negative (-) -> Advance credit held by Manager in that bucket
 *
 * Overall net balance equals the exact sum of all bucket net balances, and internal
 * category transfers always cancel out to 0 overall.
 */
public final class LedgerCalculator {

    private LedgerCalculator() {
    }

    public static MemberLedgerSummary computeMemberSummary(
            UUID memberId,
            List<OpeningEntry> openingEntries,
            List<SplitEntry> splitEntries,
            List<PaymentEntry> paymentEntries,
            List<RefundEntry> refundEntries
    ) {
        return computeMemberSummary(memberId, openingEntries, splitEntries, paymentEntries, refundEntries, List.of());
    }

    public static MemberLedgerSummary computeMemberSummary(
            UUID memberId,
            List<OpeningEntry> openingEntries,
            List<SplitEntry> splitEntries,
            List<PaymentEntry> paymentEntries,
            List<RefundEntry> refundEntries,
            List<TransferEntry> transferEntries
    ) {
        if (memberId == null) {
            throw new IllegalArgumentException("Member ID cannot be null");
        }

        Map<AccountBucket, long[]> buckets = new EnumMap<>(AccountBucket.class);
        // [0]=opening, [1]=charges, [2]=verifiedPay, [3]=pendingPay,
        // [4]=verifiedRef, [5]=pendingRef, [6]=transfersOut, [7]=transfersIn
        for (AccountBucket b : AccountBucket.values()) {
            buckets.put(b, new long[8]);
        }

        if (openingEntries != null) {
            for (OpeningEntry entry : openingEntries) {
                if (memberId.equals(entry.memberId())) {
                    AccountBucket b = entry.bucket() != null ? entry.bucket() : AccountBucket.GENERAL;
                    long[] acc = buckets.get(b);
                    acc[0] = Math.addExact(acc[0], entry.amountPaise());
                }
            }
        }

        long rent = 0L;
        long electricity = 0L;
        long cooking = 0L;
        long parcel = 0L;
        long other = 0L;

        if (splitEntries != null) {
            for (SplitEntry entry : splitEntries) {
                if (!memberId.equals(entry.memberId()) || entry.parentExpenseStatus() != ExpenseStatus.ACTIVE) {
                    continue;
                }
                AccountBucket b = AccountBucket.fromExpense(entry.category());
                long[] acc = buckets.get(b);
                acc[1] = Math.addExact(acc[1], entry.shareAmountPaise());
                switch (entry.category()) {
                    case RENT -> rent = Math.addExact(rent, entry.shareAmountPaise());
                    case ELECTRICITY -> electricity = Math.addExact(electricity, entry.shareAmountPaise());
                    case COOKING -> cooking = Math.addExact(cooking, entry.shareAmountPaise());
                    case PARCEL -> parcel = Math.addExact(parcel, entry.shareAmountPaise());
                    case OTHER -> other = Math.addExact(other, entry.shareAmountPaise());
                }
            }
        }

        if (paymentEntries != null) {
            for (PaymentEntry entry : paymentEntries) {
                if (!memberId.equals(entry.memberId())) {
                    continue;
                }
                AccountBucket b = entry.bucket() != null ? entry.bucket() : AccountBucket.GENERAL;
                long[] acc = buckets.get(b);
                if (entry.status() == TransferStatus.VERIFIED) {
                    acc[2] = Math.addExact(acc[2], entry.amountPaise());
                } else if (entry.status() == TransferStatus.PENDING) {
                    acc[3] = Math.addExact(acc[3], entry.amountPaise());
                }
            }
        }

        if (refundEntries != null) {
            for (RefundEntry entry : refundEntries) {
                if (!memberId.equals(entry.memberId())) {
                    continue;
                }
                AccountBucket b = entry.bucket() != null ? entry.bucket() : AccountBucket.GENERAL;
                long[] acc = buckets.get(b);
                if (entry.status() == TransferStatus.VERIFIED) {
                    acc[4] = Math.addExact(acc[4], entry.amountPaise());
                } else if (entry.status() == TransferStatus.PENDING) {
                    acc[5] = Math.addExact(acc[5], entry.amountPaise());
                }
            }
        }

        if (transferEntries != null) {
            for (TransferEntry entry : transferEntries) {
                if (!memberId.equals(entry.memberId()) || !entry.active()) {
                    continue;
                }
                AccountBucket from = entry.fromBucket() != null ? entry.fromBucket() : AccountBucket.GENERAL;
                AccountBucket to = entry.toBucket() != null ? entry.toBucket() : AccountBucket.GENERAL;
                buckets.get(from)[6] = Math.addExact(buckets.get(from)[6], entry.amountPaise());
                buckets.get(to)[7] = Math.addExact(buckets.get(to)[7], entry.amountPaise());
            }
        }

        long opening = 0L;
        long verifiedPayments = 0L;
        long pendingPayments = 0L;
        long verifiedRefunds = 0L;
        long pendingRefunds = 0L;
        long transfersOut = 0L;
        long transfersIn = 0L;
        long totalBucketDue = 0L;
        long totalBucketAdvance = 0L;

        List<BucketBalanceSummary> bucketSummaries = new ArrayList<>(AccountBucket.values().length);
        for (AccountBucket b : AccountBucket.values()) {
            long[] acc = buckets.get(b);
            opening = Math.addExact(opening, acc[0]);
            verifiedPayments = Math.addExact(verifiedPayments, acc[2]);
            pendingPayments = Math.addExact(pendingPayments, acc[3]);
            verifiedRefunds = Math.addExact(verifiedRefunds, acc[4]);
            pendingRefunds = Math.addExact(pendingRefunds, acc[5]);
            transfersOut = Math.addExact(transfersOut, acc[6]);
            transfersIn = Math.addExact(transfersIn, acc[7]);

            long net = Math.addExact(
                    Math.subtractExact(
                            Math.addExact(Math.subtractExact(Math.addExact(acc[0], acc[1]), acc[2]), acc[4]),
                            acc[7]
                    ),
                    acc[6]
            );

            BalanceStatus bStatus;
            long bDue = 0L;
            long bAdv = 0L;
            if (net > 0) {
                bStatus = BalanceStatus.OWES;
                bDue = net;
                totalBucketDue = Math.addExact(totalBucketDue, net);
            } else if (net < 0) {
                bStatus = BalanceStatus.ADVANCE_CREDIT;
                bAdv = Math.abs(net);
                totalBucketAdvance = Math.addExact(totalBucketAdvance, bAdv);
            } else {
                bStatus = BalanceStatus.SETTLED;
            }

            bucketSummaries.add(new BucketBalanceSummary(
                    b,
                    b.label(),
                    acc[0],
                    acc[1],
                    acc[2],
                    acc[3],
                    acc[4],
                    acc[5],
                    acc[6],
                    acc[7],
                    net,
                    bDue,
                    bAdv,
                    bStatus
            ));
        }

        long totalCharged = Math.addExact(
                Math.addExact(Math.addExact(rent, electricity), Math.addExact(cooking, parcel)),
                other
        );

        long netBalance = Math.addExact(
                Math.subtractExact(Math.addExact(opening, totalCharged), verifiedPayments),
                verifiedRefunds
        );

        BalanceStatus status;
        long amountDue = 0L;
        long advanceCredit = 0L;
        if (netBalance > 0) {
            status = BalanceStatus.OWES;
            amountDue = netBalance;
        } else if (netBalance < 0) {
            status = BalanceStatus.ADVANCE_CREDIT;
            advanceCredit = Math.abs(netBalance);
        } else {
            status = BalanceStatus.SETTLED;
        }

        return new MemberLedgerSummary(
                memberId,
                opening,
                rent,
                electricity,
                cooking,
                parcel,
                other,
                totalCharged,
                verifiedPayments,
                pendingPayments,
                verifiedRefunds,
                pendingRefunds,
                transfersOut,
                transfersIn,
                netBalance,
                amountDue,
                advanceCredit,
                totalBucketDue,
                totalBucketAdvance,
                status,
                bucketSummaries
        );
    }

    public record OpeningEntry(UUID memberId, AccountBucket bucket, long amountPaise) {
        public OpeningEntry(UUID memberId, long amountPaise) {
            this(memberId, AccountBucket.GENERAL, amountPaise);
        }
    }

    public record SplitEntry(UUID memberId, ExpenseCategory category, long shareAmountPaise, ExpenseStatus parentExpenseStatus) {
    }

    public record PaymentEntry(UUID memberId, AccountBucket bucket, long amountPaise, TransferStatus status) {
        public PaymentEntry(UUID memberId, long amountPaise, TransferStatus status) {
            this(memberId, AccountBucket.GENERAL, amountPaise, status);
        }
    }

    public record RefundEntry(UUID memberId, AccountBucket bucket, long amountPaise, TransferStatus status) {
        public RefundEntry(UUID memberId, long amountPaise, TransferStatus status) {
            this(memberId, AccountBucket.GENERAL, amountPaise, status);
        }
    }

    public record TransferEntry(
            UUID memberId,
            AccountBucket fromBucket,
            AccountBucket toBucket,
            long amountPaise,
            boolean active
    ) {
    }
}
