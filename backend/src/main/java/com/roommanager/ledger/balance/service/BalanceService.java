package com.roommanager.ledger.balance.service;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.entity.User;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.balance.dto.MemberBalanceResponse;
import com.roommanager.ledger.balance.dto.MemberBalanceResponse.BucketMonthTag;
import com.roommanager.ledger.balance.dto.RoomBalanceDashboardResponse;
import com.roommanager.ledger.engine.LedgerCalculator;
import com.roommanager.ledger.engine.LedgerCalculator.OpeningEntry;
import com.roommanager.ledger.engine.LedgerCalculator.PaymentEntry;
import com.roommanager.ledger.engine.LedgerCalculator.RefundEntry;
import com.roommanager.ledger.engine.LedgerCalculator.SplitEntry;
import com.roommanager.ledger.engine.LedgerCalculator.TransferEntry;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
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
import com.roommanager.room.entity.Member;
import com.roommanager.room.entity.Room;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class BalanceService {

    private final OpeningBalanceRepository openingBalanceRepository;
    private final ExpenseSplitRepository expenseSplitRepository;
    private final PaymentRepository paymentRepository;
    private final RefundRepository refundRepository;
    private final CategoryTransferRepository transferRepository;
    private final MemberRepository memberRepository;
    private final UserRepository userRepository;
    private final RoomAccessService roomAccessService;

    public BalanceService(
            OpeningBalanceRepository openingBalanceRepository,
            ExpenseSplitRepository expenseSplitRepository,
            PaymentRepository paymentRepository,
            RefundRepository refundRepository,
            CategoryTransferRepository transferRepository,
            MemberRepository memberRepository,
            UserRepository userRepository,
            RoomAccessService roomAccessService
    ) {
        this.openingBalanceRepository = openingBalanceRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.paymentRepository = paymentRepository;
        this.refundRepository = refundRepository;
        this.transferRepository = transferRepository;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public RoomBalanceDashboardResponse getRoomDashboard(UUID roomId, AuthenticatedUser currentUser) {
        Member currentMember = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Room room = currentMember.getRoom();

        List<Member> members = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        List<UUID> userIds = members.stream().map(Member::getUserId).filter(Objects::nonNull).toList();
        Map<UUID, String> avatarsByUserId = new HashMap<>();
        if (!userIds.isEmpty()) {
            for (User u : userRepository.findAllById(userIds)) {
                if (u.getAvatarUrl() != null) {
                    avatarsByUserId.put(u.getId(), u.getAvatarUrl());
                }
            }
        }
        List<OpeningBalance> rawOpenings = openingBalanceRepository.findByRoomIdWithMember(roomId);
        List<ExpenseSplit> rawSplits = expenseSplitRepository.findByRoomIdWithExpenseAndMember(roomId);
        List<Payment> rawPayments = paymentRepository.findByRoomIdWithMember(roomId);
        List<Refund> rawRefunds = refundRepository.findByRoomIdWithMember(roomId);
        List<CategoryTransfer> rawTransfers = transferRepository.findByRoomIdWithMember(roomId);

        List<OpeningEntry> openings = rawOpenings.stream()
                .map(ob -> new OpeningEntry(
                        ob.getMember().getId(),
                        AccountBucket.fromOpening(ob.getCategory()),
                        ob.getAmountPaise()
                ))
                .toList();
        List<SplitEntry> splits = rawSplits.stream()
                .map(s -> new SplitEntry(
                        s.getMember().getId(),
                        s.getCategory(),
                        s.getShareAmountPaise(),
                        s.getExpense().getStatus()
                ))
                .toList();
        List<PaymentEntry> payments = rawPayments.stream()
                .map(p -> new PaymentEntry(
                        p.getMember().getId(),
                        AccountBucket.fromPayment(p.getBucket()),
                        p.getAmountPaise(),
                        p.getStatus()
                ))
                .toList();
        List<RefundEntry> refunds = rawRefunds.stream()
                .map(r -> new RefundEntry(
                        r.getMember().getId(),
                        r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL,
                        r.getAmountPaise(),
                        r.getStatus()
                ))
                .toList();
        List<TransferEntry> transfers = rawTransfers.stream()
                .map(t -> new TransferEntry(
                        t.getMember().getId(),
                        t.getFromBucket(),
                        t.getToBucket(),
                        t.getAmountPaise(),
                        t.getStatus() == ExpenseStatus.ACTIVE
                ))
                .toList();

        Map<UUID, List<BucketMonthTag>> highlightsByMember = buildMonthHighlights(
                rawOpenings, rawSplits, rawPayments, rawRefunds, rawTransfers
        );

        long totalToCollect = 0L;
        long totalAdvanceCredit = 0L;
        long totalPendingPayments = 0L;
        long totalPendingRefunds = 0L;

        List<MemberBalanceResponse> memberBalances = new ArrayList<>(members.size());
        for (Member member : members) {
            MemberLedgerSummary summary = LedgerCalculator.computeMemberSummary(
                    member.getId(),
                    openings,
                    splits,
                    payments,
                    refunds,
                    transfers
            );
            // Sum per-category dues & advances separately so next-month advance rent
            // NEVER reduces Total To Collect for unpaid Cooking/Electricity/Parcel dues.
            totalToCollect += summary.totalBucketDuePaise();
            totalAdvanceCredit += summary.totalBucketAdvancePaise();
            totalPendingPayments += summary.pendingPaymentsPaise();
            totalPendingRefunds += summary.pendingRefundsPaise();

            memberBalances.add(new MemberBalanceResponse(
                    member.getId(),
                    member.getName(),
                    member.getPhone(),
                    member.getUserId() != null ? avatarsByUserId.get(member.getUserId()) : null,
                    member.getRole(),
                    member.isInCookingGroup(),
                    member.isUsesDailyParcel(),
                    member.isActive(),
                    summary,
                    highlightsByMember.getOrDefault(member.getId(), List.of())
            ));
        }

        return new RoomBalanceDashboardResponse(
                room.getId(),
                room.getName(),
                room.getCurrency(),
                totalToCollect,
                totalAdvanceCredit,
                totalToCollect - totalAdvanceCredit,
                totalPendingPayments,
                totalPendingRefunds,
                memberBalances
        );
    }

    @Transactional(readOnly = true)
    public MemberBalanceResponse getMyBalance(UUID roomId, AuthenticatedUser currentUser) {
        Member member = roomAccessService.requireActiveMember(roomId, currentUser.id());
        MemberLedgerSummary summary = computeMemberSummary(roomId, member.getId());

        String avatarUrl = member.getUserId() == null
                ? null
                : userRepository.findById(member.getUserId()).map(User::getAvatarUrl).orElse(null);

        List<OpeningBalance> rawOpenings = openingBalanceRepository.findByRoomIdAndMemberIdWithMember(roomId, member.getId());
        List<ExpenseSplit> rawSplits = expenseSplitRepository.findByRoomIdAndMemberIdWithExpenseAndMember(roomId, member.getId());
        List<Payment> rawPayments = paymentRepository.findByRoomIdAndMemberIdWithMember(roomId, member.getId());
        List<Refund> rawRefunds = refundRepository.findByRoomIdAndMemberIdWithMember(roomId, member.getId());
        List<CategoryTransfer> rawTransfers = transferRepository.findByRoomIdAndMemberIdWithMember(roomId, member.getId());
        Map<UUID, List<BucketMonthTag>> highlights = buildMonthHighlights(
                rawOpenings, rawSplits, rawPayments, rawRefunds, rawTransfers
        );

        return new MemberBalanceResponse(
                member.getId(),
                member.getName(),
                member.getPhone(),
                avatarUrl,
                member.getRole(),
                member.isInCookingGroup(),
                member.isUsesDailyParcel(),
                member.isActive(),
                summary,
                highlights.getOrDefault(member.getId(), List.of())
        );
    }

    private Map<UUID, List<BucketMonthTag>> buildMonthHighlights(
            List<OpeningBalance> openings,
            List<ExpenseSplit> splits,
            List<Payment> payments,
            List<Refund> refunds,
            List<CategoryTransfer> transfers
    ) {
        // memberId -> ("YYYY-MM|BUCKET" -> netPaise)
        Map<UUID, Map<String, Long>> netByMemberMonthBucket = new HashMap<>();

        for (OpeningBalance ob : openings) {
            AccountBucket b = AccountBucket.fromOpening(ob.getCategory());
            String m = ob.getBillingMonth() != null && !ob.getBillingMonth().isBlank()
                    ? ob.getBillingMonth()
                    : BillingMonthUtil.fromDate(ob.getAsOfDate());
            netByMemberMonthBucket
                    .computeIfAbsent(ob.getMember().getId(), ignored -> new HashMap<>())
                    .merge(m + "|" + b.name(), ob.getAmountPaise(), Long::sum);
        }
        for (ExpenseSplit s : splits) {
            if (s.getExpense().getStatus() != ExpenseStatus.ACTIVE) continue;
            AccountBucket b = AccountBucket.fromExpense(s.getCategory());
            String m = BillingMonthUtil.fromPeriodLabelOrDate(s.getExpense().getPeriodLabel(), s.getExpense().getExpenseDate());
            netByMemberMonthBucket
                    .computeIfAbsent(s.getMember().getId(), ignored -> new HashMap<>())
                    .merge(m + "|" + b.name(), s.getShareAmountPaise(), Long::sum);
        }
        for (Payment p : payments) {
            if (p.getStatus() != TransferStatus.VERIFIED) continue;
            AccountBucket b = AccountBucket.fromPayment(p.getBucket());
            String m = p.getBillingMonth() != null && !p.getBillingMonth().isBlank()
                    ? p.getBillingMonth()
                    : BillingMonthUtil.fromInstant(p.getPaidAt());
            netByMemberMonthBucket
                    .computeIfAbsent(p.getMember().getId(), ignored -> new HashMap<>())
                    .merge(m + "|" + b.name(), -p.getAmountPaise(), Long::sum);
        }
        for (Refund r : refunds) {
            if (r.getStatus() != TransferStatus.VERIFIED) continue;
            AccountBucket b = r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL;
            String m = r.getBillingMonth() != null && !r.getBillingMonth().isBlank()
                    ? r.getBillingMonth()
                    : BillingMonthUtil.fromInstant(r.getRefundedAt());
            netByMemberMonthBucket
                    .computeIfAbsent(r.getMember().getId(), ignored -> new HashMap<>())
                    .merge(m + "|" + b.name(), r.getAmountPaise(), Long::sum);
        }
        for (CategoryTransfer t : transfers) {
            if (t.getStatus() != ExpenseStatus.ACTIVE) continue;
            String fromM = t.getFromMonth() != null && !t.getFromMonth().isBlank()
                    ? t.getFromMonth()
                    : BillingMonthUtil.fromDate(t.getTransferDate());
            String toM = t.getToMonth() != null && !t.getToMonth().isBlank()
                    ? t.getToMonth()
                    : BillingMonthUtil.fromDate(t.getTransferDate());
            Map<String, Long> map = netByMemberMonthBucket
                    .computeIfAbsent(t.getMember().getId(), ignored -> new HashMap<>());
            map.merge(fromM + "|" + t.getFromBucket().name(), t.getAmountPaise(), Long::sum);
            map.merge(toM + "|" + t.getToBucket().name(), -t.getAmountPaise(), Long::sum);
        }

        Map<UUID, List<BucketMonthTag>> result = new HashMap<>();
        for (Map.Entry<UUID, Map<String, Long>> entry : netByMemberMonthBucket.entrySet()) {
            List<BucketMonthTag> tags = new ArrayList<>();
            for (Map.Entry<String, Long> mb : entry.getValue().entrySet()) {
                long net = mb.getValue();
                if (net == 0) continue;
                String[] parts = mb.getKey().split("\\|");
                String month = parts[0];
                AccountBucket bucket = AccountBucket.valueOf(parts[1]);
                tags.add(new BucketMonthTag(
                        bucket,
                        bucket.label(),
                        month,
                        BillingMonthUtil.displayLabel(month),
                        net,
                        BillingMonthUtil.isFutureMonth(month)
                ));
            }
            tags.sort((a, b) -> {
                int cmp = b.billingMonth().compareTo(a.billingMonth());
                return cmp != 0 ? cmp : Integer.compare(a.bucket().ordinal(), b.bucket().ordinal());
            });
            result.put(entry.getKey(), tags);
        }
        return result;
    }

    @Transactional(readOnly = true)
    public MemberLedgerSummary computeMemberSummary(UUID roomId, UUID memberId) {
        List<OpeningEntry> openings = openingBalanceRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId)
                .stream()
                .map(ob -> new OpeningEntry(
                        ob.getMember().getId(),
                        AccountBucket.fromOpening(ob.getCategory()),
                        ob.getAmountPaise()
                ))
                .toList();
        List<SplitEntry> splits = expenseSplitRepository
                .findByRoomIdAndMemberIdWithExpenseAndMember(roomId, memberId)
                .stream()
                .map(s -> new SplitEntry(
                        s.getMember().getId(),
                        s.getCategory(),
                        s.getShareAmountPaise(),
                        s.getExpense().getStatus()
                ))
                .toList();
        List<PaymentEntry> payments = paymentRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId)
                .stream()
                .map(p -> new PaymentEntry(
                        p.getMember().getId(),
                        AccountBucket.fromPayment(p.getBucket()),
                        p.getAmountPaise(),
                        p.getStatus()
                ))
                .toList();
        List<RefundEntry> refunds = refundRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId)
                .stream()
                .map(r -> new RefundEntry(
                        r.getMember().getId(),
                        r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL,
                        r.getAmountPaise(),
                        r.getStatus()
                ))
                .toList();
        List<TransferEntry> transfers = transferRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId)
                .stream()
                .map(t -> new TransferEntry(
                        t.getMember().getId(),
                        t.getFromBucket(),
                        t.getToBucket(),
                        t.getAmountPaise(),
                        t.getStatus() == ExpenseStatus.ACTIVE
                ))
                .toList();

        return LedgerCalculator.computeMemberSummary(memberId, openings, splits, payments, refunds, transfers);
    }
}
