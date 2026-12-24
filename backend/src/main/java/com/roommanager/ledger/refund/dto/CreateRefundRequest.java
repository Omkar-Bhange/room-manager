package com.roommanager.ledger.refund.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.PaymentMethod;
import com.roommanager.ledger.model.RefundType;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CreateRefundRequest(
        UUID memberId,

        @NotNull(message = "Refund amount in paise is required")
        @Positive(message = "Refund amount must be greater than zero paise")
        Long amountPaise,

        RefundType refundType,

        @NotNull(message = "Method is required")
        PaymentMethod method,

        @Size(max = 120, message = "Transaction reference must be at most 120 characters")
        String transactionRef,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl,

        @NotBlank(message = "A reason is required for a refund or payout")
        @Size(max = 500, message = "Reason must be at most 500 characters")
        String reason,

        Instant refundedAt,

        Boolean autoVerify
) {
    public CreateRefundRequest {
        transactionRef = transactionRef == null || transactionRef.isBlank() ? null : transactionRef.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
        reason = reason == null ? null : reason.trim();
    }
}
