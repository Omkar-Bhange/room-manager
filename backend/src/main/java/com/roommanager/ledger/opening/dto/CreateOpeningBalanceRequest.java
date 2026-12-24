package com.roommanager.ledger.opening.dto;

import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.OpeningBalanceCategory;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record CreateOpeningBalanceRequest(
        @NotNull(message = "Member ID is required")
        UUID memberId,

        @NotNull(message = "Category is required")
        OpeningBalanceCategory category,

        @NotNull(message = "Amount in paise is required (positive = due, negative = advance)")
        Long amountPaise,

        @NotNull(message = "As-of date is required")
        LocalDate asOfDate,

        @NotBlank(message = "Note explaining the opening balance is required")
        @Size(max = 500, message = "Note must be at most 500 characters")
        String note,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl
) {
    public CreateOpeningBalanceRequest {
        note = note == null ? null : note.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
    }
}
