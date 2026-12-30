package com.roommanager.ledger.payment.service;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.ledger.model.PaymentBucket;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.payment.dto.CreatePaymentRequest;
import com.roommanager.ledger.payment.dto.PaymentResponse;
import com.roommanager.ledger.payment.entity.Payment;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class PaymentService {

    private final PaymentRepository paymentRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;
    private final NotificationService notificationService;

    public PaymentService(
            PaymentRepository paymentRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService,
            NotificationService notificationService
    ) {
        this.paymentRepository = paymentRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
        this.notificationService = notificationService;
    }

    @Transactional
    public PaymentResponse createPayment(UUID roomId, CreatePaymentRequest request, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        boolean isManager = actor.getRole() == MemberRole.MANAGER;

        Member targetMember;
        if (request.memberId() == null || request.memberId().equals(actor.getId())) {
            targetMember = actor;
        } else {
            if (!isManager) {
                throw new ApiException(HttpStatus.FORBIDDEN, "You can only record payments for yourself");
            }
            targetMember = memberRepository.findByIdAndRoomId(request.memberId(), roomId)
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));
        }

        Instant now = Instant.now();
        Instant paidAt = request.paidAt() != null ? request.paidAt() : now;
        String billingMonth;
        try {
            billingMonth = BillingMonthUtil.normalizeOrDefault(
                    request.billingMonth(),
                    BillingMonthUtil.fromInstant(paidAt)
            );
        } catch (IllegalArgumentException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, ex.getMessage());
        }
        boolean verifyImmediately = isManager && !Boolean.FALSE.equals(request.autoVerify());
        TransferStatus status = verifyImmediately ? TransferStatus.VERIFIED : TransferStatus.PENDING;

        PaymentBucket bucket = request.bucket() != null ? request.bucket() : PaymentBucket.GENERAL;
        Payment payment = Payment.builder()
                .roomId(roomId)
                .member(targetMember)
                .amountPaise(request.amountPaise())
                .bucket(bucket)
                .billingMonth(billingMonth)
                .method(request.method())
                .transactionRef(request.transactionRef())
                .proofUrl(request.proofUrl())
                .status(status)
                .paidAt(paidAt)
                .submittedBy(currentUser.id())
                .verifiedAt(verifyImmediately ? now : null)
                .verifiedBy(verifyImmediately ? currentUser.id() : null)
                .note(request.note())
                .build();
        payment = paymentRepository.save(payment);

        String monthTag = BillingMonthUtil.displayLabel(billingMonth);
        String advanceSuffix = BillingMonthUtil.isFutureMonth(billingMonth) ? " (Advance)" : "";
        auditLogService.record(
                roomId,
                currentUser.id(),
                "PAYMENT",
                payment.getId(),
                verifyImmediately ? "VERIFIED" : "SUBMITTED",
                targetMember.getName() + " payment " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " for " + bucket + " [" + monthTag + "]" + advanceSuffix
                        + " via " + payment.getMethod() + " (" + status + ")"
        );

        if (verifyImmediately) {
            if (!currentUser.id().equals(targetMember.getUserId())) {
                notificationService.notifyUser(
                        roomId,
                        targetMember.getUserId(),
                        "PAYMENT_VERIFIED",
                        "Payment recorded & verified",
                        "Manager recorded your payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                                + " (" + payment.getMethod() + ").",
                        payment.getId()
                );
            }
        } else {
            notificationService.notifyUser(
                    roomId,
                    actor.getRoom().getManagerUserId(),
                    "PAYMENT_SUBMITTED",
                    "Payment awaiting verification",
                    targetMember.getName() + " submitted " + MoneyFormatter.formatInr(payment.getAmountPaise())
                            + " (" + payment.getMethod() + "). Tap to verify.",
                    payment.getId()
            );
        }

        return PaymentResponse.from(payment);
    }

    @Transactional(readOnly = true)
    public List<PaymentResponse> listPayments(
            UUID roomId,
            UUID memberId,
            TransferStatus status,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        return paymentRepository.searchByRoom(roomId, memberId, status).stream()
                .map(PaymentResponse::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<PaymentResponse> listPendingQueue(UUID roomId, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        return paymentRepository.searchByRoom(roomId, null, TransferStatus.PENDING).stream()
                .map(PaymentResponse::from)
                .toList();
    }

    @Transactional
    public PaymentResponse verifyPayment(UUID roomId, UUID paymentId, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Payment payment = findInRoom(roomId, paymentId);

        if (payment.getStatus() != TransferStatus.PENDING) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Only PENDING payments can be verified (current status: " + payment.getStatus() + ")");
        }

        payment.setStatus(TransferStatus.VERIFIED);
        payment.setVerifiedAt(Instant.now());
        payment.setVerifiedBy(currentUser.id());
        payment = paymentRepository.save(payment);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "PAYMENT",
                payment.getId(),
                "VERIFIED",
                "Verified payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " from " + payment.getMember().getName()
        );

        notificationService.notifyUser(
                roomId,
                payment.getMember().getUserId(),
                "PAYMENT_VERIFIED",
                "Payment verified",
                "Your payment of " + MoneyFormatter.formatInr(payment.getAmountPaise()) + " was verified.",
                payment.getId()
        );

        return PaymentResponse.from(payment);
    }

    @Transactional
    public PaymentResponse rejectPayment(UUID roomId, UUID paymentId, String reason, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Payment payment = findInRoom(roomId, paymentId);

        if (payment.getStatus() != TransferStatus.PENDING) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Only PENDING payments can be rejected (current status: " + payment.getStatus() + ")");
        }

        payment.setStatus(TransferStatus.REJECTED);
        payment.setRejectionReason(reason);
        payment.setVerifiedAt(Instant.now());
        payment.setVerifiedBy(currentUser.id());
        payment = paymentRepository.save(payment);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "PAYMENT",
                payment.getId(),
                "REJECTED",
                "Rejected payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " from " + payment.getMember().getName() + ". Reason: " + reason
        );

        notificationService.notifyUser(
                roomId,
                payment.getMember().getUserId(),
                "PAYMENT_REJECTED",
                "Payment rejected",
                "Your payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " was rejected. Reason: " + reason,
                payment.getId()
        );

        return PaymentResponse.from(payment);
    }

    @Transactional
    public PaymentResponse voidPayment(UUID roomId, UUID paymentId, String reason, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Payment payment = findInRoom(roomId, paymentId);

        if (payment.getStatus() == TransferStatus.VOIDED || payment.getStatus() == TransferStatus.REJECTED) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Cannot void payment in status " + payment.getStatus());
        }

        payment.setStatus(TransferStatus.VOIDED);
        payment.setVoidReason(reason);
        payment = paymentRepository.save(payment);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "PAYMENT",
                payment.getId(),
                "VOIDED",
                "Voided payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " from " + payment.getMember().getName() + ". Reason: " + reason
        );

        notificationService.notifyUser(
                roomId,
                payment.getMember().getUserId(),
                "PAYMENT_VOIDED",
                "Payment voided",
                "Your payment of " + MoneyFormatter.formatInr(payment.getAmountPaise())
                        + " was voided. Reason: " + reason,
                payment.getId()
        );

        return PaymentResponse.from(payment);
    }

    private Payment findInRoom(UUID roomId, UUID paymentId) {
        return paymentRepository.findByIdAndRoomIdWithMember(paymentId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Payment not found in this room"));
    }
}
