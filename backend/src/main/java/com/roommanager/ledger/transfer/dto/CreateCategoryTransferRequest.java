package com.roommanager.ledger.transfer.dto;

import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CreateCategoryTransferRequest(
        @NotNull(message = "Member ID is required")
        UUID memberId,

        @NotNull(message = "Source account is required")
        AccountBucket fromBucket,

        @NotNull(message = "Destination account is required")
        AccountBucket toBucket,

        @NotNull(message = "Transfer amount in paise is required")
        @Positive(message = "Transfer amount must be greater than zero")
        Long amountPaise,

        @Size(max = 7, message = "Source month must be YYYY-MM")
        String fromMonth,

        @Size(max = 7, message = "Destination month must be YYYY-MM")
        String toMonth,

        LocalDate transferDate,

        @NotBlank(message = "A note explaining the transfer is required")
        @Size(max = 500, message = "Note must be at most 500 characters")
        String note
) {
    public CreateCategoryTransferRequest {
        fromMonth = fromMonth == null || fromMonth.isBlank() ? null : fromMonth.trim();
        toMonth = toMonth == null || toMonth.isBlank() ? null : toMonth.trim();
        note = note == null ? null : note.trim();
    }
}
