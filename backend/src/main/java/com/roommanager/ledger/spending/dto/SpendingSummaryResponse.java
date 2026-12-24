package com.roommanager.ledger.spending.dto;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import com.roommanager.ledger.model.ExpenseStatus;

public record SpendingSummaryResponse(
        String selectedMonth,
        WeekSnapshot thisWeek,
        MonthBreakdown monthBreakdown,
        List<WeeklyCookingBreakdown> weeklyCooking,
        CategoryTotals allTimeTotals
) {
    public record WeekSnapshot(
            String weekLabel,
            LocalDate weekStart,
            LocalDate weekEnd,
            long cookingTotalPaise,
            long rentAndBillsTotalPaise,
            long parcelTotalPaise,
            long totalSpentPaise,
            int activeExpenseCount
    ) {
    }

    public record MonthBreakdown(
            String month,
            long rentTotalPaise,
            long electricityTotalPaise,
            long otherTotalPaise,
            long rentAndBillsSubtotalPaise,
            long cookingTotalPaise,
            long parcelTotalPaise,
            long totalSpentPaise,
            int activeExpenseCount
    ) {
    }

    public record WeeklyCookingBreakdown(
            String weekLabel,
            LocalDate weekStart,
            LocalDate weekEnd,
            long totalPaise,
            int itemCount,
            List<CookingExpenseItem> items
    ) {
    }

    public record CookingExpenseItem(
            UUID id,
            String title,
            LocalDate expenseDate,
            long totalAmountPaise,
            int splitCount,
            long perHeadPaise,
            String note,
            ExpenseStatus status,
            String proofUrl
    ) {
    }

    public record CategoryTotals(
            long rentPaise,
            long electricityPaise,
            long cookingPaise,
            long parcelPaise,
            long otherPaise,
            long totalPaise
    ) {
    }
}
