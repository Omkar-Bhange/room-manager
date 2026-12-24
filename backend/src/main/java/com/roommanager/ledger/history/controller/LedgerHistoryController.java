package com.roommanager.ledger.history.controller;

import java.util.List;
import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.history.dto.LedgerTimelineItem;
import com.roommanager.ledger.history.service.LedgerHistoryService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/ledger")
public class LedgerHistoryController {

    private final LedgerHistoryService ledgerHistoryService;

    public LedgerHistoryController(LedgerHistoryService ledgerHistoryService) {
        this.ledgerHistoryService = ledgerHistoryService;
    }

    @GetMapping
    public ResponseEntity<List<LedgerTimelineItem>> getTimeline(
            @PathVariable UUID roomId,
            @RequestParam(required = false) UUID memberId,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) String status,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(ledgerHistoryService.getTimeline(roomId, memberId, type, status, currentUser));
    }
}
