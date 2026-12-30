package com.roommanager.ledger.balance.service;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.TemporalAdjusters;
import java.time.temporal.WeekFields;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.entity.User;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse.MemberMonthBucketSummary;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse.MemberStatementItem;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse.MemberWeekSummary;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.ExpenseCategory;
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
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class MemberLedgerDetailService {

    private final BalanceService balanceService;
    private final MemberRepository memberRepository;
    private final UserRepository userRepository;
    private final OpeningBalanceRepository openingBalanceRepository;
    private final ExpenseSplitRepository expenseSplitRepository;
    private final PaymentRepository paymentRepository;
    private final RefundRepository refundRepository;
    private final CategoryTransferRepository transferRepository;
    private final RoomAccessService roomAccessService;

    public MemberLedgerDetailService(
            BalanceService balanceService,
            MemberRepository memberRepository,
            UserRepository userRepository,
            OpeningBalanceRepository openingBalanceRepository,
            ExpenseSplitRepository expenseSplitRepository,
            PaymentRepository paymentRepository,
            RefundRepository refundRepository,
            CategoryTransferRepository transferRepository,
            RoomAccessService roomAccessService
    ) {
        this.balanceService = balanceService;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
        this.openingBalanceRepository = openingBalanceRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.paymentRepository = paymentRepository;
        this.refundRepository = refundRepository;
        this.transferRepository = transferRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public MemberLedgerDetailResponse getDetail(UUID roomId, UUID memberId, AuthenticatedUser currentUser) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        Member member = memberRepository.findByIdAndRoomId(memberId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));

        String avatarUrl = member.getUserId() == null
                ? null
                : userRepository.findById(member.getUserId()).map(User::getAvatarUrl).orElse(null);

        MemberLedgerSummary summary = balanceService.computeMemberSummary(roomId, memberId);

        List<OpeningBalance> openings = openingBalanceRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
        List<ExpenseSplit> mySplits = expenseSplitRepository.findByRoomIdAndMemberIdWithExpenseAndMember(roomId, memberId);
        List<Payment> payments = paymentRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
        List<Refund> refunds = refundRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
        List<CategoryTransfer> transfers = transferRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);

        Map<UUID, Integer> splitCounts = new HashMap<>();
        if (!mySplits.isEmpty()) {
            List<UUID> expenseIds = mySplits.stream().map(s -> s.getExpense().getId()).distinct().toList();
            for (ExpenseSplit s : expenseSplitRepository.findByExpenseIdsWithMember(expenseIds)) {
                splitCounts.merge(s.getExpense().getId(), 1, Integer::sum);
            }
        }

        List<MemberStatementItem> entries = new ArrayList<>();
        Map<LocalDate, long[]> weekStats = new LinkedHashMap<>(); // [charged, outOfPocketCredit, count]
        // Key: "YYYY-MM|BUCKET" -> [opening, charges, verifiedPay, verifiedRef, transfersOut, transfersIn]
        Map<String, long[]> monthBucketStats = new HashMap<>();

        for (OpeningBalance ob : openings) {
            AccountBucket bucket = AccountBucket.fromOpening(ob.getCategory());
            String month = ob.getBillingMonth() != null && !ob.getBillingMonth().isBlank()
                    ? ob.getBillingMonth()
                    : BillingMonthUtil.fromDate(ob.getAsOfDate());
            monthBucketStats.computeIfAbsent(monthKey(month, bucket), ignored -> new long[6])[0] += ob.getAmountPaise();

            entries.add(new MemberStatementItem(
                    ob.getId(),
                    "OPENING_BALANCE",
                    bucket.name(),
                    month,
                    BillingMonthUtil.displayLabel(month),
                    BillingMonthUtil.isFutureMonth(month),
                    "Opening Balance (" + bucket.label() + ")",
                    Math.abs(ob.getAmountPaise()),
                    Math.abs(ob.getAmountPaise()),
                    ob.getAmountPaise(),
                    1,
                    ob.isLocked() ? "LOCKED" : "OPEN",
                    ob.getNote(),
                    ob.getProofUrl(),
                    ob.getAsOfDate(),
                    ob.getAsOfDate().atStartOfDay(ZoneOffset.UTC).toInstant(),
                    null, null, null
            ));
        }

        for (ExpenseSplit s : mySplits) {
            Expense e = s.getExpense();
            boolean active = e.getStatus() == ExpenseStatus.ACTIVE;
            AccountBucket bucket = AccountBucket.fromExpense(e.getCategory());
            String month = BillingMonthUtil.fromPeriodLabelOrDate(e.getPeriodLabel(), e.getExpenseDate());

            if (active) {
                monthBucketStats.computeIfAbsent(monthKey(month, bucket), ignored -> new long[6])[1] += s.getShareAmountPaise();
            }

            entries.add(new MemberStatementItem(
                    e.getId(),
                    "EXPENSE",
                    bucket.name(),
                    month,
                    BillingMonthUtil.displayLabel(month),
                    BillingMonthUtil.isFutureMonth(month),
                    e.getTitle(),
                    e.getTotalAmountPaise(),
                    s.getShareAmountPaise(),
                    active ? s.getShareAmountPaise() : 0L,
                    splitCounts.getOrDefault(e.getId(), 1),
                    e.getStatus().name(),
                    active ? e.getNote() : e.getVoidReason(),
                    e.getProofUrl(),
                    e.getExpenseDate(),
                    e.getCreatedAt(),
                    null, null, null
            ));
            if (active && e.getCategory() == ExpenseCategory.COOKING) {
                LocalDate wkStart = e.getExpenseDate().with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                long[] arr = weekStats.computeIfAbsent(wkStart, ignored -> new long[3]);
                arr[0] += s.getShareAmountPaise();
                arr[2] += 1;
            }
        }

        for (Payment p : payments) {
            boolean verified = p.getStatus() == TransferStatus.VERIFIED;
            AccountBucket bucket = AccountBucket.fromPayment(p.getBucket());
            String month = p.getBillingMonth() != null && !p.getBillingMonth().isBlank()
                    ? p.getBillingMonth()
                    : BillingMonthUtil.fromInstant(p.getPaidAt());
            boolean isAdvance = BillingMonthUtil.isFutureMonth(month);

            if (verified) {
                monthBucketStats.computeIfAbsent(monthKey(month, bucket), ignored -> new long[6])[2] += p.getAmountPaise();
            }

            String note = switch (p.getStatus()) {
                case REJECTED -> p.getRejectionReason();
                case VOIDED -> p.getVoidReason();
                default -> p.getNote();
            };
            String title = isAdvance
                    ? "Advance Payment · " + bucket.label() + " (" + p.getMethod() + ")"
                    : "Payment · " + bucket.label() + " (" + p.getMethod() + ")";

            entries.add(new MemberStatementItem(
                    p.getId(),
                    "PAYMENT",
                    bucket.name(),
                    month,
                    BillingMonthUtil.displayLabel(month),
                    isAdvance,
                    title,
                    p.getAmountPaise(),
                    p.getAmountPaise(),
                    verified ? -p.getAmountPaise() : 0L,
                    1,
                    p.getStatus().name(),
                    note,
                    p.getProofUrl(),
                    p.getPaidAt().atZone(ZoneOffset.UTC).toLocalDate(),
                    p.getPaidAt(),
                    null, null, null
            ));

            if (verified && p.getNote() != null && p.getNote().startsWith("Out-of-pocket purchase:")) {
                LocalDate paidDate = p.getPaidAt().atZone(ZoneOffset.UTC).toLocalDate();
                LocalDate wkStart = paidDate.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                long[] arr = weekStats.computeIfAbsent(wkStart, ignored -> new long[3]);
                arr[1] += p.getAmountPaise();
            }
        }

        for (Refund r : refunds) {
            boolean verified = r.getStatus() == TransferStatus.VERIFIED;
            AccountBucket bucket = r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL;
            String month = r.getBillingMonth() != null && !r.getBillingMonth().isBlank()
                    ? r.getBillingMonth()
                    : BillingMonthUtil.fromInstant(r.getRefundedAt());

            if (verified) {
                monthBucketStats.computeIfAbsent(monthKey(month, bucket), ignored -> new long[6])[3] += r.getAmountPaise();
            }

            String note = switch (r.getStatus()) {
                case REJECTED -> r.getRejectionReason();
                case VOIDED -> r.getVoidReason();
                default -> r.getReason();
            };
            entries.add(new MemberStatementItem(
                    r.getId(),
                    "REFUND",
                    bucket.name(),
                    month,
                    BillingMonthUtil.displayLabel(month),
                    false,
                    "Refund · " + bucket.label() + " (" + r.getMethod() + ")",
                    r.getAmountPaise(),
                    r.getAmountPaise(),
                    verified ? r.getAmountPaise() : 0L,
                    1,
                    r.getStatus().name(),
                    note,
                    r.getProofUrl(),
                    r.getRefundedAt().atZone(ZoneOffset.UTC).toLocalDate(),
                    r.getRefundedAt(),
                    null, null, null
            ));
        }

        for (CategoryTransfer t : transfers) {
            boolean active = t.getStatus() == ExpenseStatus.ACTIVE;
            String fromMonth = t.getFromMonth() != null && !t.getFromMonth().isBlank()
                    ? t.getFromMonth()
                    : BillingMonthUtil.fromDate(t.getTransferDate());
            String toMonth = t.getToMonth() != null && !t.getToMonth().isBlank()
                    ? t.getToMonth()
                    : BillingMonthUtil.fromDate(t.getTransferDate());

            if (active) {
                monthBucketStats.computeIfAbsent(monthKey(fromMonth, t.getFromBucket()), ignored -> new long[6])[4] += t.getAmountPaise();
                monthBucketStats.computeIfAbsent(monthKey(toMonth, t.getToBucket()), ignored -> new long[6])[5] += t.getAmountPaise();
            }

            entries.add(new MemberStatementItem(
                    t.getId(),
                    "TRANSFER",
                    t.getFromBucket().name() + "->" + t.getToBucket().name(),
                    toMonth,
                    BillingMonthUtil.displayLabel(toMonth),
                    false,
                    "Transfer: " + t.getFromBucket().label() + " → " + t.getToBucket().label(),
                    t.getAmountPaise(),
                    t.getAmountPaise(),
                    0L, // internal transfer does not change total net balance
                    1,
                    t.getStatus().name(),
                    active ? t.getNote() : t.getVoidReason(),
                    null,
                    t.getTransferDate(),
                    t.getCreatedAt(),
                    null, null, null
            ));
        }

        // Compute chronological per-category running passbook balances (oldest -> newest)
        entries.sort(Comparator.comparing(MemberStatementItem::occurredAt));
        Map<AccountBucket, Long> runningByBucket = new HashMap<>();
        List<MemberStatementItem> withPassbook = new ArrayList<>(entries.size());
        for (MemberStatementItem item : entries) {
            boolean voidedOrPending = "VOIDED".equals(item.status())
                    || "REJECTED".equals(item.status())
                    || "PENDING".equals(item.status());
            if (voidedOrPending) {
                withPassbook.add(item);
                continue;
            }
            if ("TRANSFER".equals(item.entryType())) {
                String[] parts = item.category().split("->");
                if (parts.length == 2) {
                    AccountBucket from = AccountBucket.valueOf(parts[0]);
                    AccountBucket to = AccountBucket.valueOf(parts[1]);
                    long fromBefore = runningByBucket.getOrDefault(from, 0L);
                    long fromAfter = fromBefore + item.memberSharePaise();
                    long toBefore = runningByBucket.getOrDefault(to, 0L);
                    long toAfter = toBefore - item.memberSharePaise();
                    runningByBucket.put(from, fromAfter);
                    runningByBucket.put(to, toAfter);
                    String summaryText = from.label() + ": " + formatBal(fromBefore) + " → " + formatBal(fromAfter)
                            + "  |  " + to.label() + ": " + formatBal(toBefore) + " → " + formatBal(toAfter);
                    withPassbook.add(new MemberStatementItem(
                            item.id(), item.entryType(), item.category(), item.billingMonth(),
                            item.monthLabel(), item.isAdvance(), item.title(), item.totalBillPaise(),
                            item.memberSharePaise(), item.signedEffectPaise(), item.splitCount(),
                            item.status(), item.note(), item.proofUrl(), item.date(), item.occurredAt(),
                            fromBefore, fromAfter, summaryText
                    ));
                    continue;
                }
            }
            AccountBucket bucket = parseBucketSafe(item.category());
            long before = runningByBucket.getOrDefault(bucket, 0L);
            long after = before + item.signedEffectPaise();
            runningByBucket.put(bucket, after);
            String summaryText = bucket.label() + " Bal: " + formatBal(before) + " → " + formatBal(after);
            withPassbook.add(new MemberStatementItem(
                    item.id(), item.entryType(), item.category(), item.billingMonth(),
                    item.monthLabel(), item.isAdvance(), item.title(), item.totalBillPaise(),
                    item.memberSharePaise(), item.signedEffectPaise(), item.splitCount(),
                    item.status(), item.note(), item.proofUrl(), item.date(), item.occurredAt(),
                    before, after, summaryText
            ));
        }

        // Display newest first
        withPassbook.sort(Comparator.comparing(MemberStatementItem::occurredAt).reversed());
        entries = withPassbook;

        List<LocalDate> sortedWeeks = new ArrayList<>(weekStats.keySet());
        sortedWeeks.sort(Comparator.reverseOrder());
        List<MemberWeekSummary> weeklyCooking = new ArrayList<>(sortedWeeks.size());
        for (LocalDate wkStart : sortedWeeks) {
            long[] arr = weekStats.get(wkStart);
            weeklyCooking.add(new MemberWeekSummary(
                    isoWeekLabel(wkStart),
                    wkStart,
                    wkStart.plusDays(6),
                    arr[0],
                    arr[1],
                    arr[0] - arr[1],
                    (int) arr[2]
            ));
        }

        List<MemberMonthBucketSummary> monthlyBreakdown = new ArrayList<>(monthBucketStats.size());
        for (Map.Entry<String, long[]> entry : monthBucketStats.entrySet()) {
            String[] parts = entry.getKey().split("\\|");
            String month = parts[0];
            AccountBucket bucket = AccountBucket.valueOf(parts[1]);
            long[] a = entry.getValue();
            long net = a[0] + a[1] - a[2] + a[3] + a[4] - a[5];
            monthlyBreakdown.add(new MemberMonthBucketSummary(
                    month,
                    BillingMonthUtil.displayLabel(month),
                    bucket,
                    bucket.label(),
                    a[0],
                    a[1],
                    a[2],
                    a[3],
                    a[4],
                    a[5],
                    net,
                    BillingMonthUtil.isFutureMonth(month)
            ));
        }
        monthlyBreakdown.sort(Comparator
                .comparing(MemberMonthBucketSummary::billingMonth).reversed()
                .thenComparingInt(m -> m.bucket().ordinal()));

        return new MemberLedgerDetailResponse(
                member.getId(),
                member.getName(),
                member.getPhone(),
                avatarUrl,
                member.getRole(),
                member.isInCookingGroup(),
                member.isUsesDailyParcel(),
                summary,
                weeklyCooking,
                monthlyBreakdown,
                entries
        );
    }

    private static AccountBucket parseBucketSafe(String name) {
        try {
            return AccountBucket.valueOf(name);
        } catch (IllegalArgumentException ex) {
            return AccountBucket.GENERAL;
        }
    }

    private static String formatBal(long netPaise) {
        if (netPaise > 0) {
            return MoneyFormatter.formatInr(netPaise) + " due";
        }
        if (netPaise < 0) {
            return MoneyFormatter.formatInr(Math.abs(netPaise)) + " adv";
        }
        return "₹0.00";
    }

    private static String monthKey(String month, AccountBucket bucket) {
        return month + "|" + bucket.name();
    }

    private static String isoWeekLabel(LocalDate weekStart) {
        WeekFields wf = WeekFields.ISO;
        return String.format("%d-W%02d",
                weekStart.get(wf.weekBasedYear()),
                weekStart.get(wf.weekOfWeekBasedYear()));
    }
}
