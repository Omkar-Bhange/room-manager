package com.roommanager.ledger.expense.controller;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.expense.dto.CreateExpenseRequest;
import com.roommanager.ledger.expense.dto.ExpenseResponse;
import com.roommanager.ledger.expense.dto.GenerateMonthlyRentRequest;
import com.roommanager.ledger.expense.dto.QuickParcelRequest;
import com.roommanager.ledger.expense.dto.VoidExpenseRequest;
import com.roommanager.ledger.expense.service.ExpenseService;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/expenses")
public class ExpenseController {

    private final ExpenseService expenseService;

    public ExpenseController(ExpenseService expenseService) {
        this.expenseService = expenseService;
    }

    @PostMapping
    public ResponseEntity<ExpenseResponse> createExpense(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreateExpenseRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(expenseService.createExpense(roomId, request, currentUser));
    }

    @PostMapping("/monthly-rent")
    public ResponseEntity<ExpenseResponse> generateMonthlyRent(
            @PathVariable UUID roomId,
            @Valid @RequestBody GenerateMonthlyRentRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(expenseService.generateMonthlyRent(roomId, request, currentUser));
    }

    @PostMapping("/daily-parcel")
    public ResponseEntity<ExpenseResponse> addDailyParcel(
            @PathVariable UUID roomId,
            @Valid @RequestBody QuickParcelRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(expenseService.addDailyParcel(roomId, request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<ExpenseResponse>> listExpenses(
            @PathVariable UUID roomId,
            @RequestParam(required = false) ExpenseCategory category,
            @RequestParam(required = false) ExpenseStatus status,
            @RequestParam(required = false) String periodLabel,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(expenseService.listExpenses(roomId, category, status, periodLabel, currentUser));
    }

    @GetMapping("/{expenseId}")
    public ResponseEntity<ExpenseResponse> getExpense(
            @PathVariable UUID roomId,
            @PathVariable UUID expenseId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(expenseService.getExpense(roomId, expenseId, currentUser));
    }

    @PostMapping("/{expenseId}/void")
    public ResponseEntity<ExpenseResponse> voidExpense(
            @PathVariable UUID roomId,
            @PathVariable UUID expenseId,
            @Valid @RequestBody VoidExpenseRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(expenseService.voidExpense(roomId, expenseId, request, currentUser));
    }
}
