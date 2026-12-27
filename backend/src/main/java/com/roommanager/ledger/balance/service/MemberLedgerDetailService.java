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
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse.MemberStatementItem;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse.MemberWeekSummary;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.opening.entity.OpeningBalance;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.entity.Payment;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.entity.Refund;
import com.roommanager.ledger.refund.repository.RefundRepository;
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
    private final RoomAccessService roomAccessService;

    public MemberLedgerDetailService(
            BalanceService balanceService,
            MemberRepository memberRepository,
            UserRepository userRepository,
            OpeningBalanceRepository openingBalanceRepository,
            ExpenseSplitRepository expenseSplitRepository,
            PaymentRepository paymentRepository,
            RefundRepository refundRepository,
            RoomAccessService roomAccessService
    ) {
        this.balanceService = balanceService;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
        this.openingBalanceRepository = openingBalanceRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.paymentRepository = paymentRepository;
        this.refundRepository = refundRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public MemberLedgerDetailResponse getDetail(UUID roomId, UUID memberId, AuthenticatedUser currentUser) {
        // Any active room member can inspect detailed ledgers for 100% transparency.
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

        // Split count map for every expense this member participated in
        Map<UUID, Integer> splitCounts = new HashMap<>();
        if (!mySplits.isEmpty()) {
            List<UUID> expenseIds = mySplits.stream().map(s -> s.getExpense().getId()).distinct().toList();
            for (ExpenseSplit s : expenseSplitRepository.findByExpenseIdsWithMember(expenseIds)) {
                splitCounts.merge(s.getExpense().getId(), 1, Integer::sum);
            }
        }

        List<MemberStatementItem> entries = new ArrayList<>();
        Map<LocalDate, long[]> weekStats = new LinkedHashMap<>(); // [charged, outOfPocketCredit, count]

        for (OpeningBalance ob : openings) {
            entries.add(new MemberStatementItem(
                    ob.getId(),
                    "OPENING_BALANCE",
                    ob.getCategory().name(),
                    "Opening Balance (" + ob.getCategory() + ")",
                    Math.abs(ob.getAmountPaise()),
                    Math.abs(ob.getAmountPaise()),
                    ob.getAmountPaise(),
                    1,
                    ob.isLocked() ? "LOCKED" : "OPEN",
                    ob.getNote(),
                    ob.getProofUrl(),
                    ob.getAsOfDate(),
                    ob.getAsOfDate().atStartOfDay(ZoneOffset.UTC).toInstant()
            ));
        }

        for (ExpenseSplit s : mySplits) {
            Expense e = s.getExpense();
            boolean active = e.getStatus() == ExpenseStatus.ACTIVE;
            entries.add(new MemberStatementItem(
                    e.getId(),
                    "EXPENSE",
                    e.getCategory().name(),
                    e.getTitle(),
                    e.getTotalAmountPaise(),
                    s.getShareAmountPaise(),
                    active ? s.getShareAmountPaise() : 0L,
                    splitCounts.getOrDefault(e.getId(), 1),
                    e.getStatus().name(),
                    active ? e.getNote() : e.getVoidReason(),
                    e.getProofUrl(),
                    e.getExpenseDate(),
                    e.getCreatedAt()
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
            String note = switch (p.getStatus()) {
                case REJECTED -> p.getRejectionReason();
                case VOIDED -> p.getVoidReason();
                default -> p.getNote();
            };
            entries.add(new MemberStatementItem(
                    p.getId(),
                    "PAYMENT",
                    p.getBucket().name(),
                    "Payment (" + p.getMethod() + ")",
                    p.getAmountPaise(),
                    p.getAmountPaise(),
                    verified ? -p.getAmountPaise() : 0L,
                    1,
                    p.getStatus().name(),
                    note,
                    p.getProofUrl(),
                    p.getPaidAt().atZone(ZoneOffset.UTC).toLocalDate(),
                    p.getPaidAt()
            ));
            // Track out-of-pocket cooking credits inside the member's weekly cooking summary!
            if (verified && p.getNote() != null && p.getNote().startsWith("Out-of-pocket purchase:")) {
                LocalDate paidDate = p.getPaidAt().atZone(ZoneOffset.UTC).toLocalDate();
                LocalDate wkStart = paidDate.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                long[] arr = weekStats.computeIfAbsent(wkStart, ignored -> new long[3]);
                arr[1] += p.getAmountPaise();
            }
        }

        for (Refund r : refunds) {
            boolean verified = r.getStatus() == TransferStatus.VERIFIED;
            String note = switch (r.getStatus()) {
                case REJECTED -> r.getRejectionReason();
                case VOIDED -> r.getVoidReason();
                default -> r.getReason();
            };
            entries.add(new MemberStatementItem(
                    r.getId(),
                    "REFUND",
                    r.getRefundType().name(),
                    "Refund / Payout (" + r.getMethod() + ")",
                    r.getAmountPaise(),
                    r.getAmountPaise(),
                    verified ? r.getAmountPaise() : 0L,
                    1,
                    r.getStatus().name(),
                    note,
                    r.getProofUrl(),
                    r.getRefundedAt().atZone(ZoneOffset.UTC).toLocalDate(),
                    r.getRefundedAt()
            ));
        }

        entries.sort(Comparator.comparing(MemberStatementItem::occurredAt).reversed());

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
                entries
        );
    }

    private static String isoWeekLabel(LocalDate weekStart) {
        WeekFields wf = WeekFields.ISO;
        return String.format("%d-W%02d",
                weekStart.get(wf.weekBasedYear()),
                weekStart.get(wf.weekOfWeekBasedYear()));
    }
}
