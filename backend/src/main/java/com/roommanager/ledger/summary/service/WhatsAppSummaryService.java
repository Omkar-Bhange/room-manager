package com.roommanager.ledger.summary.service;

import java.time.LocalDate;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.balance.dto.MemberBalanceResponse;
import com.roommanager.ledger.balance.dto.RoomBalanceDashboardResponse;
import com.roommanager.ledger.balance.service.BalanceService;
import com.roommanager.ledger.engine.BucketBalanceSummary;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class WhatsAppSummaryService {

    private final BalanceService balanceService;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;

    public WhatsAppSummaryService(
            BalanceService balanceService,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService
    ) {
        this.balanceService = balanceService;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public String buildRoomSummary(UUID roomId, AuthenticatedUser currentUser) {
        RoomBalanceDashboardResponse dash = balanceService.getRoomDashboard(roomId, currentUser);
        StringBuilder sb = new StringBuilder();
        sb.append("*").append(dash.roomName()).append(" — Balance Summary*\n");
        sb.append("Date: ").append(LocalDate.now()).append("\n\n");

        for (MemberBalanceResponse m : dash.members()) {
            MemberLedgerSummary s = m.summary();
            sb.append("• ").append(m.name()).append(": ").append(formatStatus(s)).append("\n");
        }

        sb.append("\nTotal To Collect: ").append(MoneyFormatter.formatInr(dash.totalToCollectPaise()));
        sb.append("\nAdvance Credit Held: ").append(MoneyFormatter.formatInr(dash.totalAdvanceCreditPaise()));
        return sb.toString();
    }

    @Transactional(readOnly = true)
    public String buildMemberSummary(UUID roomId, UUID memberId, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Member member = memberRepository.findByIdAndRoomId(memberId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));
        MemberLedgerSummary s = balanceService.computeMemberSummary(roomId, member.getId());

        StringBuilder sb = new StringBuilder();
        sb.append("*").append(actor.getRoom().getName()).append(" — ").append(member.getName()).append("*\n");
        sb.append("Date: ").append(LocalDate.now()).append("\n\n");
        sb.append("Opening Balance: ").append(MoneyFormatter.formatInr(s.openingBalancePaise())).append("\n");
        sb.append("Rent: ").append(MoneyFormatter.formatInr(s.rentChargesPaise())).append("\n");
        sb.append("Electricity: ").append(MoneyFormatter.formatInr(s.electricityChargesPaise())).append("\n");
        sb.append("Cooking: ").append(MoneyFormatter.formatInr(s.cookingChargesPaise())).append("\n");
        sb.append("Daily Parcel: ").append(MoneyFormatter.formatInr(s.parcelChargesPaise())).append("\n");
        if (s.otherChargesPaise() > 0) {
            sb.append("Other: ").append(MoneyFormatter.formatInr(s.otherChargesPaise())).append("\n");
        }
        sb.append("Verified Paid: -").append(MoneyFormatter.formatInr(s.verifiedPaymentsPaise())).append("\n");
        if (s.verifiedRefundsPaise() > 0) {
            sb.append("Advance Refunds / Payouts: +").append(MoneyFormatter.formatInr(s.verifiedRefundsPaise())).append("\n");
        }
        if (s.bucketBalances() != null && !s.bucketBalances().isEmpty()) {
            sb.append("\n*Account-wise Balance:*\n");
            for (BucketBalanceSummary b : s.bucketBalances()) {
                if (b.netBalancePaise() == 0 && b.chargesPaise() == 0 && b.verifiedPaymentsPaise() == 0) {
                    continue;
                }
                String state = switch (b.balanceStatus()) {
                    case OWES -> "Due " + MoneyFormatter.formatInr(b.amountDuePaise());
                    case ADVANCE_CREDIT -> "Advance " + MoneyFormatter.formatInr(b.advanceCreditPaise());
                    case SETTLED -> "Settled";
                };
                sb.append("• ").append(b.label()).append(": ").append(state).append("\n");
            }
        }
        sb.append("\n*Net Status: ").append(formatStatus(s)).append("*");
        return sb.toString();
    }

    private static String formatStatus(MemberLedgerSummary s) {
        if (s.totalBucketDuePaise() > 0 && s.totalBucketAdvancePaise() > 0) {
            return "Due " + MoneyFormatter.formatInr(s.totalBucketDuePaise())
                    + " | Separate Advance " + MoneyFormatter.formatInr(s.totalBucketAdvancePaise());
        }
        return switch (s.balanceStatus()) {
            case OWES -> "Due " + MoneyFormatter.formatInr(s.amountDuePaise());
            case SETTLED -> "Settled (₹0.00)";
            case ADVANCE_CREDIT -> "Advance Credit " + MoneyFormatter.formatInr(s.advanceCreditPaise());
        };
    }
}
