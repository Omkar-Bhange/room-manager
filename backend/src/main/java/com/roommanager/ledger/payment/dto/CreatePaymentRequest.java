package com.roommanager.ledger.payment.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.PaymentBucket;
import com.roommanager.ledger.model.PaymentMethod;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CreatePaymentRequest(
        UUID memberId,

        @NotNull(message = "Payment amount in paise is required")
        @Positive(message = "Payment amount must be greater than zero paise")
        Long amountPaise,

        PaymentBucket bucket,

        @Size(max = 7, message = "Billing month must be YYYY-MM")
        String billingMonth,

        @NotNull(message = "Payment method is required")
        PaymentMethod method,

        @Size(max = 120, message = "Transaction reference must be at most 120 characters")
        String transactionRef,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl,

        Instant paidAt,

        @Size(max = 500, message = "Note must be at most 500 characters")
        String note,

        Boolean autoVerify
) {
    public CreatePaymentRequest {
        billingMonth = billingMonth == null || billingMonth.isBlank() ? null : billingMonth.trim();
        transactionRef = transactionRef == null || transactionRef.isBlank() ? null : transactionRef.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
        note = note == null || note.isBlank() ? null : note.trim();
    }
}
