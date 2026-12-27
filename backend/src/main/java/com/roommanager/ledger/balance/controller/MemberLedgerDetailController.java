package com.roommanager.ledger.balance.controller;

import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.ledger.balance.dto.MemberLedgerDetailResponse;
import com.roommanager.ledger.balance.service.MemberLedgerDetailService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/members")
public class MemberLedgerDetailController {

    private final MemberLedgerDetailService detailService;

    public MemberLedgerDetailController(MemberLedgerDetailService detailService) {
        this.detailService = detailService;
    }

    @GetMapping("/{memberId}/ledger-detail")
    public ResponseEntity<MemberLedgerDetailResponse> getMemberLedgerDetail(
            @PathVariable UUID roomId,
            @PathVariable UUID memberId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(detailService.getDetail(roomId, memberId, currentUser));
    }
}
