package com.roommanager.ledger.expense.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.PeriodType;
import com.roommanager.ledger.model.SplitMode;

public record ExpenseResponse(
        UUID id,
        UUID roomId,
        UUID createdBy,
        ExpenseCategory category,
        PeriodType periodType,
        String periodLabel,
        String title,
        long totalAmountPaise,
        SplitMode splitMode,
        String proofUrl,
        String note,
        LocalDate expenseDate,
        ExpenseStatus status,
        String voidReason,
        Instant voidedAt,
        UUID voidedBy,
        Instant createdAt,
        List<ExpenseSplitResponse> splits
) {
    public static ExpenseResponse from(Expense expense, List<ExpenseSplitResponse> splits) {
        return new ExpenseResponse(
                expense.getId(),
                expense.getRoomId(),
                expense.getCreatedBy(),
                expense.getCategory(),
                expense.getPeriodType(),
                expense.getPeriodLabel(),
                expense.getTitle(),
                expense.getTotalAmountPaise(),
                expense.getSplitMode(),
                expense.getProofUrl(),
                expense.getNote(),
                expense.getExpenseDate(),
                expense.getStatus(),
                expense.getVoidReason(),
                expense.getVoidedAt(),
                expense.getVoidedBy(),
                expense.getCreatedAt(),
                splits
        );
    }
}
