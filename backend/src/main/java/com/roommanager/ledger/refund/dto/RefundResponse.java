package com.roommanager.ledger.refund.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.PaymentMethod;
import com.roommanager.ledger.model.RefundType;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.refund.entity.Refund;

public record RefundResponse(
        UUID id,
        UUID roomId,
        UUID memberId,
        String memberName,
        long amountPaise,
        RefundType refundType,
        AccountBucket bucket,
        String billingMonth,
        PaymentMethod method,
        String transactionRef,
        String proofUrl,
        TransferStatus status,
        String reason,
        String rejectionReason,
        String voidReason,
        Instant refundedAt,
        UUID requestedBy,
        Instant verifiedAt,
        UUID verifiedBy,
        Instant createdAt
) {
    public static RefundResponse from(Refund r) {
        return new RefundResponse(
                r.getId(),
                r.getRoomId(),
                r.getMember().getId(),
                r.getMember().getName(),
                r.getAmountPaise(),
                r.getRefundType(),
                r.getBucket(),
                r.getBillingMonth(),
                r.getMethod(),
                r.getTransactionRef(),
                r.getProofUrl(),
                r.getStatus(),
                r.getReason(),
                r.getRejectionReason(),
                r.getVoidReason(),
                r.getRefundedAt(),
                r.getRequestedBy(),
                r.getVerifiedAt(),
                r.getVerifiedBy(),
                r.getCreatedAt()
        );
    }
}
