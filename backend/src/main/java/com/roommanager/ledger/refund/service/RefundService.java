package com.roommanager.ledger.refund.service;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.balance.service.BalanceService;
import com.roommanager.ledger.engine.BucketBalanceSummary;
import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.ledger.model.RefundType;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.refund.dto.CreateRefundRequest;
import com.roommanager.ledger.refund.dto.RefundResponse;
import com.roommanager.ledger.refund.entity.Refund;
import com.roommanager.ledger.refund.repository.RefundRepository;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class RefundService {

    private final RefundRepository refundRepository;
    private final MemberRepository memberRepository;
    private final BalanceService balanceService;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;
    private final NotificationService notificationService;

    public RefundService(
            RefundRepository refundRepository,
            MemberRepository memberRepository,
            BalanceService balanceService,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService,
            NotificationService notificationService
    ) {
        this.refundRepository = refundRepository;
        this.memberRepository = memberRepository;
        this.balanceService = balanceService;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
        this.notificationService = notificationService;
    }

    @Transactional
    public RefundResponse createRefund(UUID roomId, CreateRefundRequest request, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        boolean isManager = actor.getRole() == MemberRole.MANAGER;

        Member targetMember;
        if (request.memberId() == null || request.memberId().equals(actor.getId())) {
            targetMember = actor;
        } else {
            if (!isManager) {
                throw new ApiException(HttpStatus.FORBIDDEN, "You can only request advance refunds for yourself");
            }
            targetMember = memberRepository.findByIdAndRoomId(request.memberId(), roomId)
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));
        }

        RefundType refundType = request.refundType() != null ? request.refundType() : RefundType.ADVANCE_WITHDRAWAL;
        AccountBucket bucket = request.bucket() != null ? request.bucket() : AccountBucket.GENERAL;
        if (refundType == RefundType.ADVANCE_WITHDRAWAL) {
            ensureSufficientAdvanceCredit(roomId, targetMember, bucket, request.amountPaise());
        }

        Instant now = Instant.now();
        Instant refundedAt = request.refundedAt() != null ? request.refundedAt() : now;
        String billingMonth;
        try {
            billingMonth = BillingMonthUtil.normalizeOrDefault(
                    request.billingMonth(),
                    BillingMonthUtil.fromInstant(refundedAt)
            );
        } catch (IllegalArgumentException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, ex.getMessage());
        }
        boolean verifyImmediately = isManager && !Boolean.FALSE.equals(request.autoVerify());
        TransferStatus status = verifyImmediately ? TransferStatus.VERIFIED : TransferStatus.PENDING;

        Refund refund = Refund.builder()
                .roomId(roomId)
                .member(targetMember)
                .amountPaise(request.amountPaise())
                .refundType(refundType)
                .bucket(bucket)
                .billingMonth(billingMonth)
                .method(request.method())
                .transactionRef(request.transactionRef())
                .proofUrl(request.proofUrl())
                .status(status)
                .reason(request.reason())
                .refundedAt(refundedAt)
                .requestedBy(currentUser.id())
                .verifiedAt(verifyImmediately ? now : null)
                .verifiedBy(verifyImmediately ? currentUser.id() : null)
                .build();
        refund = refundRepository.save(refund);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "REFUND",
                refund.getId(),
                verifyImmediately ? "VERIFIED" : "REQUESTED",
                refundType + " of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " from " + bucket.label() + " [" + BillingMonthUtil.displayLabel(billingMonth) + "]"
                        + " for " + targetMember.getName() + " via " + refund.getMethod()
                        + " (" + status + "). Reason: " + refund.getReason()
        );

        if (verifyImmediately) {
            if (!currentUser.id().equals(targetMember.getUserId())) {
                notificationService.notifyUser(
                        roomId,
                        targetMember.getUserId(),
                        "REFUND_VERIFIED",
                        "Refund / payout recorded",
                        refundType + " of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                                + " (" + refund.getMethod() + ") was recorded. Reason: " + refund.getReason(),
                        refund.getId()
                );
            }
        } else {
            notificationService.notifyUser(
                    roomId,
                    actor.getRoom().getManagerUserId(),
                    "REFUND_REQUESTED",
                    "Advance withdrawal requested",
                    targetMember.getName() + " requested " + MoneyFormatter.formatInr(refund.getAmountPaise())
                            + " back. Reason: " + refund.getReason(),
                    refund.getId()
            );
        }

        return RefundResponse.from(refund);
    }

    @Transactional(readOnly = true)
    public List<RefundResponse> listRefunds(
            UUID roomId,
            UUID memberId,
            TransferStatus status,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        return refundRepository.searchByRoom(roomId, memberId, status).stream()
                .map(RefundResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<RefundResponse> listPendingQueue(UUID roomId, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        return refundRepository.searchByRoom(roomId, null, TransferStatus.PENDING).stream()
                .map(RefundResponse::from)
                .toList();
    }

    @Transactional
    public RefundResponse verifyRefund(UUID roomId, UUID refundId, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Refund refund = findInRoom(roomId, refundId);

        if (refund.getStatus() != TransferStatus.PENDING) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Only PENDING refunds can be verified (current status: " + refund.getStatus() + ")");
        }

        if (refund.getRefundType() == RefundType.ADVANCE_WITHDRAWAL) {
            ensureSufficientAdvanceCredit(roomId, refund.getMember(), refund.getBucket(), refund.getAmountPaise());
        }

        refund.setStatus(TransferStatus.VERIFIED);
        refund.setVerifiedAt(Instant.now());
        refund.setVerifiedBy(currentUser.id());
        refund = refundRepository.save(refund);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "REFUND",
                refund.getId(),
                "VERIFIED",
                "Verified " + refund.getRefundType() + " of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " back to " + refund.getMember().getName()
        );

        notificationService.notifyUser(
                roomId,
                refund.getMember().getUserId(),
                "REFUND_VERIFIED",
                "Refund verified",
                "Your " + refund.getRefundType() + " of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " was verified.",
                refund.getId()
        );

        return RefundResponse.from(refund);
    }

    @Transactional
    public RefundResponse rejectRefund(UUID roomId, UUID refundId, String reason, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Refund refund = findInRoom(roomId, refundId);

        if (refund.getStatus() != TransferStatus.PENDING) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Only PENDING refunds can be rejected (current status: " + refund.getStatus() + ")");
        }

        refund.setStatus(TransferStatus.REJECTED);
        refund.setRejectionReason(reason);
        refund.setVerifiedAt(Instant.now());
        refund.setVerifiedBy(currentUser.id());
        refund = refundRepository.save(refund);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "REFUND",
                refund.getId(),
                "REJECTED",
                "Rejected refund of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " for " + refund.getMember().getName() + ". Reason: " + reason
        );

        notificationService.notifyUser(
                roomId,
                refund.getMember().getUserId(),
                "REFUND_REJECTED",
                "Refund rejected",
                "Your refund request of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " was rejected. Reason: " + reason,
                refund.getId()
        );

        return RefundResponse.from(refund);
    }

    @Transactional
    public RefundResponse voidRefund(UUID roomId, UUID refundId, String reason, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Refund refund = findInRoom(roomId, refundId);

        if (refund.getStatus() == TransferStatus.VOIDED || refund.getStatus() == TransferStatus.REJECTED) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Cannot void refund in status " + refund.getStatus());
        }

        refund.setStatus(TransferStatus.VOIDED);
        refund.setVoidReason(reason);
        refund = refundRepository.save(refund);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "REFUND",
                refund.getId(),
                "VOIDED",
                "Voided refund of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " for " + refund.getMember().getName() + ". Reason: " + reason
        );

        notificationService.notifyUser(
                roomId,
                refund.getMember().getUserId(),
                "REFUND_VOIDED",
                "Refund voided",
                "Refund of " + MoneyFormatter.formatInr(refund.getAmountPaise())
                        + " was voided. Reason: " + reason,
                refund.getId()
        );

        return RefundResponse.from(refund);
    }

    private void ensureSufficientAdvanceCredit(UUID roomId, Member member, AccountBucket bucket, long requestedAmountPaise) {
        MemberLedgerSummary summary = balanceService.computeMemberSummary(roomId, member.getId());
        long bucketAdvance = summary.bucketBalances().stream()
                .filter(b -> b.bucket() == bucket)
                .mapToLong(BucketBalanceSummary::advanceCreditPaise)
                .findFirst()
                .orElse(0L);
        if (requestedAmountPaise > bucketAdvance) {
            String hint = summary.totalBucketAdvancePaise() > 0 && bucketAdvance == 0
                    ? " Your advance credit is in another category (" + MoneyFormatter.formatInr(summary.totalBucketAdvancePaise())
                      + " total across other accounts). Select the matching account or ask Manager to transfer."
                    : " Manager may use TEMPORARY_PAYOUT if lending extra money.";
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "Requested withdrawal (" + MoneyFormatter.formatInr(requestedAmountPaise)
                            + ") exceeds available advance credit in " + bucket.label() + " ("
                            + MoneyFormatter.formatInr(bucketAdvance) + ")." + hint
            );
        }
    }

    private Refund findInRoom(UUID roomId, UUID refundId) {
        return refundRepository.findByIdAndRoomIdWithMember(refundId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Refund not found in this room"));
    }
}
