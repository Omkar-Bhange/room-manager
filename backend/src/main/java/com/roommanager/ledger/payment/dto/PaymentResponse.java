package com.roommanager.ledger.payment.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.PaymentBucket;
import com.roommanager.ledger.model.PaymentMethod;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.payment.entity.Payment;

public record PaymentResponse(
        UUID id,
        UUID roomId,
        UUID memberId,
        String memberName,
        long amountPaise,
        PaymentBucket bucket,
        String billingMonth,
        PaymentMethod method,
        String transactionRef,
        String proofUrl,
        TransferStatus status,
        String rejectionReason,
        String voidReason,
        Instant paidAt,
        UUID submittedBy,
        Instant verifiedAt,
        UUID verifiedBy,
        String note,
        Instant createdAt
) {
    public static PaymentResponse from(Payment p) {
        return new PaymentResponse(
                p.getId(),
                p.getRoomId(),
                p.getMember().getId(),
                p.getMember().getName(),
                p.getAmountPaise(),
                p.getBucket(),
                p.getBillingMonth(),
                p.getMethod(),
                p.getTransactionRef(),
                p.getProofUrl(),
                p.getStatus(),
                p.getRejectionReason(),
                p.getVoidReason(),
                p.getPaidAt(),
                p.getSubmittedBy(),
                p.getVerifiedAt(),
                p.getVerifiedBy(),
                p.getNote(),
                p.getCreatedAt()
        );
    }
}
