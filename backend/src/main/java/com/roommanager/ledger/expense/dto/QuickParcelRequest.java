package com.roommanager.ledger.expense.dto;

import java.time.LocalDate;
import java.util.UUID;

import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record QuickParcelRequest(
        UUID memberId,

        @Positive(message = "Parcel amount must be greater than zero paise")
        Long amountPaise,

        @Size(max = 200, message = "Title must be at most 200 characters")
        String title,

        LocalDate expenseDate,

        @Size(max = 500, message = "Note must be at most 500 characters")
        String note,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl
) {
    public QuickParcelRequest {
        title = title == null || title.isBlank() ? null : title.trim();
        note = note == null || note.isBlank() ? null : note.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
    }
}
