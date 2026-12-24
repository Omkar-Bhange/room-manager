package com.roommanager.ledger.spending.controller;

import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.spending.dto.SpendingSummaryResponse;
import com.roommanager.ledger.spending.service.SpendingSummaryService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/spending")
public class SpendingSummaryController {

    private final SpendingSummaryService spendingSummaryService;

    public SpendingSummaryController(SpendingSummaryService spendingSummaryService) {
        this.spendingSummaryService = spendingSummaryService;
    }

    @GetMapping("/summary")
    public ResponseEntity<SpendingSummaryResponse> getSummary(
            @PathVariable UUID roomId,
            @RequestParam(required = false) String month,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(spendingSummaryService.getSummary(roomId, month, currentUser));
    }
}
