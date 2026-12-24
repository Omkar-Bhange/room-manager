package com.roommanager.ledger.balance.controller;

import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.balance.dto.MemberBalanceResponse;
import com.roommanager.ledger.balance.dto.RoomBalanceDashboardResponse;
import com.roommanager.ledger.balance.service.BalanceService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/balances")
public class BalanceController {

    private final BalanceService balanceService;

    public BalanceController(BalanceService balanceService) {
        this.balanceService = balanceService;
    }

    @GetMapping
    public ResponseEntity<RoomBalanceDashboardResponse> getRoomDashboard(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(balanceService.getRoomDashboard(roomId, currentUser));
    }

    @GetMapping("/me")
    public ResponseEntity<MemberBalanceResponse> getMyBalance(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(balanceService.getMyBalance(roomId, currentUser));
    }
}
