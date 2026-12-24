package com.roommanager.ledger.spending.service;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.temporal.TemporalAdjusters;
import java.time.temporal.WeekFields;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse.CategoryTotals;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse.CookingExpenseItem;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse.MonthBreakdown;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse.WeekSnapshot;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse.WeeklyCookingBreakdown;
import com.roommanager.room.service.RoomAccessService;

@Service
public class SpendingSummaryService {

    private final ExpenseRepository expenseRepository;
    private final ExpenseSplitRepository expenseSplitRepository;
    private final RoomAccessService roomAccessService;

    public SpendingSummaryService(
            ExpenseRepository expenseRepository,
            ExpenseSplitRepository expenseSplitRepository,
            RoomAccessService roomAccessService
    ) {
        this.expenseRepository = expenseRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.roomAccessService = roomAccessService;
    }

    @Transactional(readOnly = true)
    public SpendingSummaryResponse getSummary(UUID roomId, String monthParam, AuthenticatedUser currentUser) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());

        YearMonth selectedMonth = parseMonthOrCurrent(monthParam);
        LocalDate today = LocalDate.now();
        LocalDate thisWeekStart = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate thisWeekEnd = thisWeekStart.plusDays(6);

        List<Expense> allExpenses = expenseRepository.searchByRoom(roomId, null, null, null);
        Map<UUID, Integer> splitCounts = new LinkedHashMap<>();
        if (!allExpenses.isEmpty()) {
            List<UUID> ids = allExpenses.stream().map(Expense::getId).toList();
            for (ExpenseSplit s : expenseSplitRepository.findByExpenseIdsWithMember(ids)) {
                splitCounts.merge(s.getExpense().getId(), 1, Integer::sum);
            }
        }

        // This week snapshot
        long wkCooking = 0L;
        long wkRentAndBills = 0L;
        long wkParcel = 0L;
        int wkCount = 0;

        // Selected month totals
        long mRent = 0L;
        long mElec = 0L;
        long mOther = 0L;
        long mCooking = 0L;
        long mParcel = 0L;
        int mCount = 0;

        // All-time active totals
        long aRent = 0L;
        long aElec = 0L;
        long aCooking = 0L;
        long aParcel = 0L;
        long aOther = 0L;

        // Weekly cooking groups for the selected month (ISO Mon-Sun weeks)
        Map<LocalDate, List<Expense>> cookingByWeekStart = new LinkedHashMap<>();

        for (Expense e : allExpenses) {
            boolean isActive = e.getStatus() == ExpenseStatus.ACTIVE;
            LocalDate date = e.getExpenseDate();
            long amt = e.getTotalAmountPaise();

            if (isActive) {
                switch (e.getCategory()) {
                    case RENT -> aRent += amt;
                    case ELECTRICITY -> aElec += amt;
                    case COOKING -> aCooking += amt;
                    case PARCEL -> aParcel += amt;
                    case OTHER -> aOther += amt;
                }

                if (!date.isBefore(thisWeekStart) && !date.isAfter(thisWeekEnd)) {
                    wkCount++;
                    switch (e.getCategory()) {
                        case COOKING -> wkCooking += amt;
                        case PARCEL -> wkParcel += amt;
                        case RENT, ELECTRICITY, OTHER -> wkRentAndBills += amt;
                    }
                }
            }

            if (YearMonth.from(date).equals(selectedMonth)) {
                if (isActive) {
                    mCount++;
                    switch (e.getCategory()) {
                        case RENT -> mRent += amt;
                        case ELECTRICITY -> mElec += amt;
                        case COOKING -> mCooking += amt;
                        case PARCEL -> mParcel += amt;
                        case OTHER -> mOther += amt;
                    }
                }
                if (e.getCategory() == ExpenseCategory.COOKING) {
                    LocalDate weekStart = date.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
                    cookingByWeekStart.computeIfAbsent(weekStart, ignored -> new ArrayList<>()).add(e);
                }
            }
        }

        List<LocalDate> sortedWeeks = new ArrayList<>(cookingByWeekStart.keySet());
        sortedWeeks.sort(Comparator.reverseOrder());

        List<WeeklyCookingBreakdown> weeklyCooking = new ArrayList<>(sortedWeeks.size());
        for (LocalDate weekStart : sortedWeeks) {
            List<Expense> weekExpenses = cookingByWeekStart.get(weekStart);
            weekExpenses.sort(Comparator.comparing(Expense::getExpenseDate)
                    .thenComparing(Expense::getCreatedAt)
                    .reversed());

            long total = 0L;
            int activeItems = 0;
            List<CookingExpenseItem> items = new ArrayList<>(weekExpenses.size());
            for (Expense e : weekExpenses) {
                int splitCount = splitCounts.getOrDefault(e.getId(), 0);
                long perHead = splitCount > 0 ? e.getTotalAmountPaise() / splitCount : 0L;
                if (e.getStatus() == ExpenseStatus.ACTIVE) {
                    total += e.getTotalAmountPaise();
                    activeItems++;
                }
                items.add(new CookingExpenseItem(
                        e.getId(),
                        e.getTitle(),
                        e.getExpenseDate(),
                        e.getTotalAmountPaise(),
                        splitCount,
                        perHead,
                        e.getStatus() == ExpenseStatus.VOIDED ? e.getVoidReason() : e.getNote(),
                        e.getStatus(),
                        e.getProofUrl()
                ));
            }
            weeklyCooking.add(new WeeklyCookingBreakdown(
                    isoWeekLabel(weekStart),
                    weekStart,
                    weekStart.plusDays(6),
                    total,
                    activeItems,
                    items
            ));
        }

        long mRentBills = mRent + mElec + mOther;
        long mTotal = mRentBills + mCooking + mParcel;
        long aTotal = aRent + aElec + aCooking + aParcel + aOther;

        return new SpendingSummaryResponse(
                selectedMonth.toString(),
                new WeekSnapshot(
                        isoWeekLabel(thisWeekStart),
                        thisWeekStart,
                        thisWeekEnd,
                        wkCooking,
                        wkRentAndBills,
                        wkParcel,
                        wkCooking + wkRentAndBills + wkParcel,
                        wkCount
                ),
                new MonthBreakdown(
                        selectedMonth.toString(),
                        mRent,
                        mElec,
                        mOther,
                        mRentBills,
                        mCooking,
                        mParcel,
                        mTotal,
                        mCount
                ),
                weeklyCooking,
                new CategoryTotals(aRent, aElec, aCooking, aParcel, aOther, aTotal)
        );
    }

    private static YearMonth parseMonthOrCurrent(String monthParam) {
        if (monthParam == null || monthParam.isBlank()) {
            return YearMonth.now();
        }
        try {
            return YearMonth.parse(monthParam.trim());
        } catch (Exception ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Month must be in YYYY-MM format (e.g. 2026-12)");
        }
    }

    private static String isoWeekLabel(LocalDate weekStart) {
        WeekFields wf = WeekFields.ISO;
        int week = weekStart.get(wf.weekOfWeekBasedYear());
        int year = weekStart.get(wf.weekBasedYear());
        return String.format("%d-W%02d", year, week);
    }
}
