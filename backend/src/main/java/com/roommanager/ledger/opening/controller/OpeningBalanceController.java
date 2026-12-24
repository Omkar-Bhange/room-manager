package com.roommanager.ledger.opening.controller;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.opening.dto.CreateOpeningBalanceRequest;
import com.roommanager.ledger.opening.dto.OpeningBalanceResponse;
import com.roommanager.ledger.opening.dto.UpdateOpeningBalanceRequest;
import com.roommanager.ledger.opening.service.OpeningBalanceService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/opening-balances")
public class OpeningBalanceController {

    private final OpeningBalanceService openingBalanceService;

    public OpeningBalanceController(OpeningBalanceService openingBalanceService) {
        this.openingBalanceService = openingBalanceService;
    }

    @PostMapping
    public ResponseEntity<OpeningBalanceResponse> create(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreateOpeningBalanceRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(openingBalanceService.create(roomId, request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<OpeningBalanceResponse>> list(
            @PathVariable UUID roomId,
            @RequestParam(required = false) UUID memberId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(openingBalanceService.list(roomId, memberId, currentUser));
    }

    @PatchMapping("/{openingBalanceId}")
    public ResponseEntity<OpeningBalanceResponse> update(
            @PathVariable UUID roomId,
            @PathVariable UUID openingBalanceId,
            @Valid @RequestBody UpdateOpeningBalanceRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(openingBalanceService.update(roomId, openingBalanceId, request, currentUser));
    }

    @PostMapping("/{openingBalanceId}/confirm")
    public ResponseEntity<OpeningBalanceResponse> confirm(
            @PathVariable UUID roomId,
            @PathVariable UUID openingBalanceId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(openingBalanceService.confirmByMember(roomId, openingBalanceId, currentUser));
    }

    @PostMapping("/{openingBalanceId}/lock")
    public ResponseEntity<OpeningBalanceResponse> lock(
            @PathVariable UUID roomId,
            @PathVariable UUID openingBalanceId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(openingBalanceService.lock(roomId, openingBalanceId, currentUser));
    }
}
