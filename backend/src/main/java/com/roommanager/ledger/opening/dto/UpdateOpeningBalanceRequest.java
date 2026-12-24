package com.roommanager.ledger.opening.dto;

import java.time.LocalDate;

import com.roommanager.ledger.model.OpeningBalanceCategory;

import jakarta.validation.constraints.Size;

public record UpdateOpeningBalanceRequest(
        OpeningBalanceCategory category,

        Long amountPaise,

        LocalDate asOfDate,

        @Size(min = 1, max = 500, message = "Note must be between 1 and 500 characters")
        String note,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl
) {
    public UpdateOpeningBalanceRequest {
        note = note == null ? null : note.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
    }
}
