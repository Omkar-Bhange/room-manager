package com.roommanager.ledger.engine;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.roommanager.ledger.engine.LedgerCalculator.OpeningEntry;
import com.roommanager.ledger.engine.LedgerCalculator.PaymentEntry;
import com.roommanager.ledger.engine.LedgerCalculator.RefundEntry;
import com.roommanager.ledger.engine.LedgerCalculator.SplitEntry;
import com.roommanager.ledger.model.BalanceStatus;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.TransferStatus;

class LedgerCalculatorTest {

    @Test
    void computesPositiveOpeningChargesAndIgnoresPendingPaymentsAndVoidedExpenses() {
        UUID rahul = UUID.randomUUID();

        // Opening: +₹2,400 due
        List<OpeningEntry> openings = List.of(new OpeningEntry(rahul, 240_000L));
        // Charges: ₹1,500 rent + ₹500 cooking (ACTIVE) + ₹999 mistake (VOIDED - ignored!)
        List<SplitEntry> splits = List.of(
                new SplitEntry(rahul, ExpenseCategory.RENT, 150_000L, ExpenseStatus.ACTIVE),
                new SplitEntry(rahul, ExpenseCategory.COOKING, 50_000L, ExpenseStatus.ACTIVE),
                new SplitEntry(rahul, ExpenseCategory.OTHER, 99_900L, ExpenseStatus.VOIDED)
        );
        // Payments: ₹1,000 verified + ₹800 pending (ignored in net balance!) + ₹500 rejected (ignored!)
        List<PaymentEntry> payments = List.of(
                new PaymentEntry(rahul, 100_000L, TransferStatus.VERIFIED),
                new PaymentEntry(rahul, 80_000L, TransferStatus.PENDING),
                new PaymentEntry(rahul, 50_000L, TransferStatus.REJECTED)
        );

        MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(rahul, openings, splits, payments, List.of());

        // 2400 + 2000 - 1000 = +3400 owes
        assertThat(summary.openingBalancePaise()).isEqualTo(240_000L);
        assertThat(summary.rentChargesPaise()).isEqualTo(150_000L);
        assertThat(summary.cookingChargesPaise()).isEqualTo(50_000L);
        assertThat(summary.otherChargesPaise()).isZero();
        assertThat(summary.totalChargedPaise()).isEqualTo(200_000L);
        assertThat(summary.verifiedPaymentsPaise()).isEqualTo(100_000L);
        assertThat(summary.pendingPaymentsPaise()).isEqualTo(80_000L);
        assertThat(summary.netBalancePaise()).isEqualTo(340_000L);
        assertThat(summary.amountDuePaise()).isEqualTo(340_000L);
        assertThat(summary.advanceCreditPaise()).isZero();
        assertThat(summary.balanceStatus()).isEqualTo(BalanceStatus.OWES);
    }

    @Test
    void negativeOpeningAdvanceOffsetsNextMonthRentToSettled() {
        UUID amit = UUID.randomUUID();

        // Advance credit -₹1,500 + ₹1,500 rent = ₹0 settled
        MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(
                amit,
                List.of(new OpeningEntry(amit, -150_000L)),
                List.of(new SplitEntry(amit, ExpenseCategory.RENT, 150_000L, ExpenseStatus.ACTIVE)),
                List.of(),
                List.of()
        );

        assertThat(summary.netBalancePaise()).isZero();
        assertThat(summary.amountDuePaise()).isZero();
        assertThat(summary.advanceCreditPaise()).isZero();
        assertThat(summary.balanceStatus()).isEqualTo(BalanceStatus.SETTLED);
    }

    @Test
    void advanceWithdrawalRefundReducesAdvanceCredit() {
        UUID amit = UUID.randomUUID();

        // Paid ₹3,000 advance -> needs ₹1,000 back (verified refund) + ₹500 refund still pending
        MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(
                amit,
                List.of(),
                List.of(),
                List.of(new PaymentEntry(amit, 300_000L, TransferStatus.VERIFIED)),
                List.of(
                        new RefundEntry(amit, 100_000L, TransferStatus.VERIFIED),
                        new RefundEntry(amit, 50_000L, TransferStatus.PENDING),
                        new RefundEntry(amit, 20_000L, TransferStatus.REJECTED),
                        new RefundEntry(amit, 10_000L, TransferStatus.VOIDED)
                )
        );

        // 0 + 0 - 3000 + 1000 = -2000 (₹2,000 advance credit remains)
        assertThat(summary.verifiedPaymentsPaise()).isEqualTo(300_000L);
        assertThat(summary.verifiedRefundsPaise()).isEqualTo(100_000L);
        assertThat(summary.pendingRefundsPaise()).isEqualTo(50_000L);
        assertThat(summary.netBalancePaise()).isEqualTo(-200_000L);
        assertThat(summary.advanceCreditPaise()).isEqualTo(200_000L);
        assertThat(summary.amountDuePaise()).isZero();
        assertThat(summary.balanceStatus()).isEqualTo(BalanceStatus.ADVANCE_CREDIT);
    }

    @Test
    void memberSixDailyParcelRunningLedgerWithPartialPayments() {
        UUID memberSix = UUID.randomUUID();

        // Past parcels opening ₹650 + lunch ₹80 + dinner ₹90 - partial payment ₹500 = +₹320 due
        MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(
                memberSix,
                List.of(new OpeningEntry(memberSix, 65_000L)),
                List.of(
                        new SplitEntry(memberSix, ExpenseCategory.PARCEL, 8_000L, ExpenseStatus.ACTIVE),
                        new SplitEntry(memberSix, ExpenseCategory.PARCEL, 9_000L, ExpenseStatus.ACTIVE)
                ),
                List.of(new PaymentEntry(memberSix, 50_000L, TransferStatus.VERIFIED)),
                List.of()
        );

        assertThat(summary.parcelChargesPaise()).isEqualTo(17_000L);
        assertThat(summary.netBalancePaise()).isEqualTo(32_000L);
        assertThat(summary.balanceStatus()).isEqualTo(BalanceStatus.OWES);
    }

    @Test
    void temporaryCashPayoutWhenSettledCreatesDueBalance() {
        UUID member = UUID.randomUUID();

        MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(
                member,
                List.of(),
                List.of(),
                List.of(),
                List.of(new RefundEntry(member, 50_000L, TransferStatus.VERIFIED))
        );

        assertThat(summary.netBalancePaise()).isEqualTo(50_000L);
        assertThat(summary.amountDuePaise()).isEqualTo(50_000L);
        assertThat(summary.balanceStatus()).isEqualTo(BalanceStatus.OWES);
    }
}
