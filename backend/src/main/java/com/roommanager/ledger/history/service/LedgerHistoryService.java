package com.roommanager.ledger.history.service;

import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.history.dto.LedgerTimelineItem;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.opening.entity.OpeningBalance;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.entity.Payment;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.entity.Refund;
import com.roommanager.ledger.refund.repository.RefundRepository;
import com.roommanager.ledger.transfer.entity.CategoryTransfer;
import com.roommanager.ledger.transfer.repository.CategoryTransferRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class LedgerHistoryService {

    private final OpeningBalanceRepository openingBalanceRepository;
    private final ExpenseRepository expenseRepository;
    private final ExpenseSplitRepository expenseSplitRepository;
    private final PaymentRepository paymentRepository;
    private final RefundRepository refundRepository;
    private final CategoryTransferRepository transferRepository;
    private final RoomAccessService roomAccessService;

    public LedgerHistoryService(
            OpeningBalanceRepository openingBalanceRepository,
            ExpenseRepository expenseRepository,
            ExpenseSplitRepository expenseSplitRepository,
            PaymentRepository paymentRepository,
            RefundRepository refundRepository,
            CategoryTransferRepository transferRepository,
            RoomAccessService roomAccessService
    ) {
        this.openingBalanceRepository = openingBalanceRepository;
        this.expenseRepository = expenseRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.paymentRepository = paymentRepository;
        this.refundRepository = refundRepository;
        this.transferRepository = transferRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public List<LedgerTimelineItem> getTimeline(
            UUID roomId,
            UUID memberId,
            String entryTypeFilter,
            String statusFilter,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());

        String normalizedType = normalizeUpper(entryTypeFilter);
        String normalizedStatus = normalizeUpper(statusFilter);
        List<LedgerTimelineItem> items = new ArrayList<>();

        if (matchesType(normalizedType, "OPENING_BALANCE")) {
            List<OpeningBalance> openings = memberId == null
                    ? openingBalanceRepository.findByRoomIdWithMember(roomId)
                    : openingBalanceRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
            for (OpeningBalance ob : openings) {
                String status = ob.isLocked() ? "LOCKED" : "OPEN";
                if (!matchesStatus(normalizedStatus, status)) {
                    continue;
                }
                AccountBucket bucket = AccountBucket.fromOpening(ob.getCategory());
                String month = ob.getBillingMonth() != null && !ob.getBillingMonth().isBlank()
                        ? ob.getBillingMonth()
                        : BillingMonthUtil.fromDate(ob.getAsOfDate());
                items.add(new LedgerTimelineItem(
                        ob.getId(),
                        "OPENING_BALANCE",
                        "Opening Balance (" + bucket.label() + ")",
                        bucket.name(),
                        month,
                        BillingMonthUtil.displayLabel(month),
                        BillingMonthUtil.isFutureMonth(month),
                        ob.getMember().getId(),
                        ob.getMember().getName(),
                        Math.abs(ob.getAmountPaise()),
                        ob.getAmountPaise(),
                        status,
                        ob.getNote(),
                        ob.getProofUrl(),
                        ob.getAsOfDate().atStartOfDay(ZoneOffset.UTC).toInstant()
                ));
            }
        }

        if (matchesType(normalizedType, "EXPENSE")) {
            if (memberId == null) {
                List<Expense> expenses = expenseRepository.searchByRoom(roomId, null, null, null);
                for (Expense e : expenses) {
                    String status = e.getStatus().name();
                    if (!matchesStatus(normalizedStatus, status)) {
                        continue;
                    }
                    String month = BillingMonthUtil.fromPeriodLabelOrDate(e.getPeriodLabel(), e.getExpenseDate());
                    long effect = e.getStatus() == ExpenseStatus.ACTIVE ? e.getTotalAmountPaise() : 0L;
                    items.add(new LedgerTimelineItem(
                            e.getId(),
                            "EXPENSE",
                            e.getTitle(),
                            AccountBucket.fromExpense(e.getCategory()).name(),
                            month,
                            BillingMonthUtil.displayLabel(month),
                            BillingMonthUtil.isFutureMonth(month),
                            null,
                            null,
                            e.getTotalAmountPaise(),
                            effect,
                            status,
                            e.getStatus() == ExpenseStatus.VOIDED ? e.getVoidReason() : e.getNote(),
                            e.getProofUrl(),
                            e.getCreatedAt()
                    ));
                }
            } else {
                List<ExpenseSplit> splits = expenseSplitRepository
                        .findByRoomIdAndMemberIdWithExpenseAndMember(roomId, memberId);
                Map<UUID, ExpenseSplit> byExpense = new HashMap<>();
                for (ExpenseSplit s : splits) {
                    byExpense.put(s.getExpense().getId(), s);
                }
                for (ExpenseSplit s : byExpense.values()) {
                    Expense e = s.getExpense();
                    String status = e.getStatus().name();
                    if (!matchesStatus(normalizedStatus, status)) {
                        continue;
                    }
                    String month = BillingMonthUtil.fromPeriodLabelOrDate(e.getPeriodLabel(), e.getExpenseDate());
                    long effect = e.getStatus() == ExpenseStatus.ACTIVE ? s.getShareAmountPaise() : 0L;
                    items.add(new LedgerTimelineItem(
                            e.getId(),
                            "EXPENSE",
                            e.getTitle(),
                            AccountBucket.fromExpense(e.getCategory()).name(),
                            month,
                            BillingMonthUtil.displayLabel(month),
                            BillingMonthUtil.isFutureMonth(month),
                            s.getMember().getId(),
                            s.getMember().getName(),
                            s.getShareAmountPaise(),
                            effect,
                            status,
                            e.getStatus() == ExpenseStatus.VOIDED ? e.getVoidReason() : e.getNote(),
                            e.getProofUrl(),
                            e.getCreatedAt()
                    ));
                }
            }
        }

        if (matchesType(normalizedType, "PAYMENT")) {
            List<Payment> payments = paymentRepository.searchByRoom(roomId, memberId, null);
            for (Payment p : payments) {
                String status = p.getStatus().name();
                if (!matchesStatus(normalizedStatus, status)) {
                    continue;
                }
                AccountBucket bucket = AccountBucket.fromPayment(p.getBucket());
                String month = p.getBillingMonth() != null && !p.getBillingMonth().isBlank()
                        ? p.getBillingMonth()
                        : BillingMonthUtil.fromInstant(p.getPaidAt());
                boolean isAdvance = BillingMonthUtil.isFutureMonth(month);
                long effect = p.getStatus() == TransferStatus.VERIFIED ? -p.getAmountPaise() : 0L;
                String note = switch (p.getStatus()) {
                    case REJECTED -> p.getRejectionReason();
                    case VOIDED -> p.getVoidReason();
                    default -> p.getNote();
                };
                String title = isAdvance
                        ? "Advance · " + bucket.label() + " (" + p.getMethod() + ")"
                        : "Payment · " + bucket.label() + " (" + p.getMethod() + ")";
                items.add(new LedgerTimelineItem(
                        p.getId(),
                        "PAYMENT",
                        title,
                        bucket.name(),
                        month,
                        BillingMonthUtil.displayLabel(month),
                        isAdvance,
                        p.getMember().getId(),
                        p.getMember().getName(),
                        p.getAmountPaise(),
                        effect,
                        status,
                        note,
                        p.getProofUrl(),
                        p.getPaidAt()
                ));
            }
        }

        if (matchesType(normalizedType, "REFUND")) {
            List<Refund> refunds = refundRepository.searchByRoom(roomId, memberId, null);
            for (Refund r : refunds) {
                String status = r.getStatus().name();
                if (!matchesStatus(normalizedStatus, status)) {
                    continue;
                }
                AccountBucket bucket = r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL;
                String month = r.getBillingMonth() != null && !r.getBillingMonth().isBlank()
                        ? r.getBillingMonth()
                        : BillingMonthUtil.fromInstant(r.getRefundedAt());
                long effect = r.getStatus() == TransferStatus.VERIFIED ? r.getAmountPaise() : 0L;
                String note = switch (r.getStatus()) {
                    case REJECTED -> r.getRejectionReason();
                    case VOIDED -> r.getVoidReason();
                    default -> r.getReason();
                };
                items.add(new LedgerTimelineItem(
                        r.getId(),
                        "REFUND",
                        "Refund · " + bucket.label() + " (" + r.getMethod() + ")",
                        bucket.name(),
                        month,
                        BillingMonthUtil.displayLabel(month),
                        false,
                        r.getMember().getId(),
                        r.getMember().getName(),
                        r.getAmountPaise(),
                        effect,
                        status,
                        note,
                        r.getProofUrl(),
                        r.getRefundedAt()
                ));
            }
        }

        if (matchesType(normalizedType, "TRANSFER")) {
            List<CategoryTransfer> transfers = memberId == null
                    ? transferRepository.findByRoomIdWithMember(roomId)
                    : transferRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
            for (CategoryTransfer t : transfers) {
                String status = t.getStatus().name();
                if (!matchesStatus(normalizedStatus, status)) {
                    continue;
                }
                String month = t.getToMonth() != null && !t.getToMonth().isBlank()
                        ? t.getToMonth()
                        : BillingMonthUtil.fromDate(t.getTransferDate());
                items.add(new LedgerTimelineItem(
                        t.getId(),
                        "TRANSFER",
                        "Transfer: " + t.getFromBucket().label() + " → " + t.getToBucket().label(),
                        t.getFromBucket().name() + "->" + t.getToBucket().name(),
                        month,
                        BillingMonthUtil.displayLabel(month),
                        false,
                        t.getMember().getId(),
                        t.getMember().getName(),
                        t.getAmountPaise(),
                        0L,
                        status,
                        t.getStatus() == ExpenseStatus.VOIDED ? t.getVoidReason() : t.getNote(),
                        null,
                        t.getCreatedAt()
                ));
            }
        }

        items.sort(Comparator.comparing(LedgerTimelineItem::occurredAt).reversed());
        return items;
    }

    private static String normalizeUpper(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.trim().toUpperCase(Locale.ROOT);
    }

    private static boolean matchesType(String filter, String actual) {
        return filter == null || filter.equals(actual);
    }

    private static boolean matchesStatus(String filter, String actual) {
        return filter == null || filter.equals(actual);
    }
}
