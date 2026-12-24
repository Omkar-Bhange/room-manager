package com.roommanager.ledger.engine;

import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.model.BalanceStatus;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.TransferStatus;

/**
 * Pure ledger calculation engine.
 * Formula:
 *   Net Balance = Opening Balance + Active Charged Shares - Verified Payments + Verified Refunds
 *
 * Sign convention:
 *   Positive (+) -> Member owes Manager
 *   Zero     (0) -> Settled
 *   Negative (-) -> Advance credit held by Manager (offsets future charges or can be refunded back)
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
        if (memberId == null) {
            throw new IllegalArgumentException("Member ID cannot be null");
        }

        long opening = 0L;
        if (openingEntries != null) {
            for (OpeningEntry entry : openingEntries) {
                if (memberId.equals(entry.memberId())) {
                    opening = Math.addExact(opening, entry.amountPaise());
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
                switch (entry.category()) {
                    case RENT -> rent = Math.addExact(rent, entry.shareAmountPaise());
                    case ELECTRICITY -> electricity = Math.addExact(electricity, entry.shareAmountPaise());
                    case COOKING -> cooking = Math.addExact(cooking, entry.shareAmountPaise());
                    case PARCEL -> parcel = Math.addExact(parcel, entry.shareAmountPaise());
                    case OTHER -> other = Math.addExact(other, entry.shareAmountPaise());
                }
            }
        }

        long totalCharged = Math.addExact(
                Math.addExact(Math.addExact(rent, electricity), Math.addExact(cooking, parcel)),
                other
        );

        long verifiedPayments = 0L;
        long pendingPayments = 0L;
        if (paymentEntries != null) {
            for (PaymentEntry entry : paymentEntries) {
                if (!memberId.equals(entry.memberId())) {
                    continue;
                }
                if (entry.status() == TransferStatus.VERIFIED) {
                    verifiedPayments = Math.addExact(verifiedPayments, entry.amountPaise());
                } else if (entry.status() == TransferStatus.PENDING) {
                    pendingPayments = Math.addExact(pendingPayments, entry.amountPaise());
                }
            }
        }

        long verifiedRefunds = 0L;
        long pendingRefunds = 0L;
        if (refundEntries != null) {
            for (RefundEntry entry : refundEntries) {
                if (!memberId.equals(entry.memberId())) {
                    continue;
                }
                if (entry.status() == TransferStatus.VERIFIED) {
                    verifiedRefunds = Math.addExact(verifiedRefunds, entry.amountPaise());
                } else if (entry.status() == TransferStatus.PENDING) {
                    pendingRefunds = Math.addExact(pendingRefunds, entry.amountPaise());
                }
            }
        }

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
                netBalance,
                amountDue,
                advanceCredit,
                status
        );
    }

    public record OpeningEntry(UUID memberId, long amountPaise) {
    }

    public record SplitEntry(UUID memberId, ExpenseCategory category, long shareAmountPaise, ExpenseStatus parentExpenseStatus) {
    }

    public record PaymentEntry(UUID memberId, long amountPaise, TransferStatus status) {
    }

    public record RefundEntry(UUID memberId, long amountPaise, TransferStatus status) {
    }
}
