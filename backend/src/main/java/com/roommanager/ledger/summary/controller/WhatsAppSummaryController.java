package com.roommanager.ledger.summary.controller;

import java.util.Map;
import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.summary.service.WhatsAppSummaryService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/summary")
public class WhatsAppSummaryController {

    private final WhatsAppSummaryService whatsAppSummaryService;

    public WhatsAppSummaryController(WhatsAppSummaryService whatsAppSummaryService) {
        this.whatsAppSummaryService = whatsAppSummaryService;
    }

    @GetMapping("/whatsapp")
    public ResponseEntity<Map<String, String>> roomWhatsAppSummary(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(Map.of("message", whatsAppSummaryService.buildRoomSummary(roomId, currentUser)));
    }

    @GetMapping("/whatsapp/{memberId}")
    public ResponseEntity<Map<String, String>> memberWhatsAppSummary(
            @PathVariable UUID roomId,
            @PathVariable UUID memberId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(Map.of("message", whatsAppSummaryService.buildMemberSummary(roomId, memberId, currentUser)));
    }
}
