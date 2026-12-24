package com.roommanager.ledger.expense.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record VoidExpenseRequest(
        @NotBlank(message = "A reason is required to void an expense")
        @Size(max = 500, message = "Void reason must be at most 500 characters")
        String reason
) {
    public VoidExpenseRequest {
        reason = reason == null ? null : reason.trim();
    }
}
