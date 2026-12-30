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
import com.roommanager.ledger.balance.dto.RoomBalanceDashboardResponse;
import com.roommanager.ledger.engine.LedgerCalculator;
import com.roommanager.ledger.engine.LedgerCalculator.OpeningEntry;
import com.roommanager.ledger.engine.LedgerCalculator.PaymentEntry;
import com.roommanager.ledger.engine.LedgerCalculator.RefundEntry;
import com.roommanager.ledger.engine.LedgerCalculator.SplitEntry;
import com.roommanager.ledger.engine.LedgerCalculator.TransferEntry;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.repository.RefundRepository;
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
        List<OpeningEntry> openings = openingBalanceRepository.findByRoomIdWithMember(roomId).stream()
                .map(ob -> new OpeningEntry(
                        ob.getMember().getId(),
                        AccountBucket.fromOpening(ob.getCategory()),
                        ob.getAmountPaise()
                ))
                .toList();
        List<SplitEntry> splits = expenseSplitRepository.findByRoomIdWithExpenseAndMember(roomId).stream()
                .map(s -> new SplitEntry(
                        s.getMember().getId(),
                        s.getCategory(),
                        s.getShareAmountPaise(),
                        s.getExpense().getStatus()
                ))
                .toList();
        List<PaymentEntry> payments = paymentRepository.findByRoomIdWithMember(roomId).stream()
                .map(p -> new PaymentEntry(
                        p.getMember().getId(),
                        AccountBucket.fromPayment(p.getBucket()),
                        p.getAmountPaise(),
                        p.getStatus()
                ))
                .toList();
        List<RefundEntry> refunds = refundRepository.findByRoomIdWithMember(roomId).stream()
                .map(r -> new RefundEntry(
                        r.getMember().getId(),
                        r.getBucket() != null ? r.getBucket() : AccountBucket.GENERAL,
                        r.getAmountPaise(),
                        r.getStatus()
                ))
                .toList();
        List<TransferEntry> transfers = transferRepository.findByRoomIdWithMember(roomId).stream()
                .map(t -> new TransferEntry(
                        t.getMember().getId(),
                        t.getFromBucket(),
                        t.getToBucket(),
                        t.getAmountPaise(),
                        t.getStatus() == ExpenseStatus.ACTIVE
                ))
                .toList();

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
            totalToCollect += summary.amountDuePaise();
            totalAdvanceCredit += summary.advanceCreditPaise();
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
                    summary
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

        return new MemberBalanceResponse(
                member.getId(),
                member.getName(),
                member.getPhone(),
                avatarUrl,
                member.getRole(),
                member.isInCookingGroup(),
                member.isUsesDailyParcel(),
                member.isActive(),
                summary
        );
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
