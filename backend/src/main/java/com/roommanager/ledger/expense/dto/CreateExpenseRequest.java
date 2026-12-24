package com.roommanager.ledger.expense.dto;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.PeriodType;
import com.roommanager.ledger.model.SplitMode;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record CreateExpenseRequest(
        @NotNull(message = "Category is required")
        ExpenseCategory category,

        @NotNull(message = "Period type is required")
        PeriodType periodType,

        @NotBlank(message = "Period label is required (e.g. 2026-12, 2026-W51, 2026-12-24)")
        @Size(max = 32, message = "Period label must be at most 32 characters")
        String periodLabel,

        @NotBlank(message = "Title is required")
        @Size(max = 200, message = "Title must be at most 200 characters")
        String title,

        @NotNull(message = "Total amount in paise is required")
        @Positive(message = "Total amount must be greater than zero paise")
        Long totalAmountPaise,

        @NotNull(message = "Split mode is required")
        SplitMode splitMode,

        List<UUID> selectedMemberIds,

        Map<UUID, Long> customSplits,

        @NotNull(message = "Expense date is required")
        LocalDate expenseDate,

        @Size(max = 500, message = "Note must be at most 500 characters")
        String note,

        @Size(max = 2000, message = "Proof URL is too long")
        String proofUrl,

        /** Optional: roommate who paid out-of-pocket (automatically credited with a verified payment). */
        UUID paidByMemberId
) {
    public CreateExpenseRequest {
        periodLabel = periodLabel == null ? null : periodLabel.trim();
        title = title == null ? null : title.trim();
        note = note == null || note.isBlank() ? null : note.trim();
        proofUrl = proofUrl == null || proofUrl.isBlank() ? null : proofUrl.trim();
    }
}
