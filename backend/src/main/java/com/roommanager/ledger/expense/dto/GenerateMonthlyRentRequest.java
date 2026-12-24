package com.roommanager.ledger.expense.dto;

import java.time.LocalDate;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record GenerateMonthlyRentRequest(
        @NotBlank(message = "Period label is required (format YYYY-MM, e.g. 2026-12)")
        @Pattern(regexp = "^\\d{4}-(0[1-9]|1[0-2])$", message = "Period label must be in YYYY-MM format")
        String periodLabel,

        @Positive(message = "Rent amount must be greater than zero paise")
        Long totalAmountPaise,

        LocalDate expenseDate,

        @Size(max = 200, message = "Title must be at most 200 characters")
        String title,

        @Size(max = 500, message = "Note must be at most 500 characters")
        String note,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl
) {
    public GenerateMonthlyRentRequest {
        periodLabel = periodLabel == null ? null : periodLabel.trim();
        title = title == null || title.isBlank() ? null : title.trim();
        note = note == null || note.isBlank() ? null : note.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
    }
}
