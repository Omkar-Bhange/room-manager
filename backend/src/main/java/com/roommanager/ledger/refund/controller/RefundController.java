package com.roommanager.ledger.refund.controller;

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
import com.roommanager.common.api.ReasonRequest;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.refund.dto.CreateRefundRequest;
import com.roommanager.ledger.refund.dto.RefundResponse;
import com.roommanager.ledger.refund.service.RefundService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/refunds")
public class RefundController {

    private final RefundService refundService;

    public RefundController(RefundService refundService) {
        this.refundService = refundService;
    }

    @PostMapping
    public ResponseEntity<RefundResponse> createRefund(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreateRefundRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(refundService.createRefund(roomId, request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<RefundResponse>> listRefunds(
            @PathVariable UUID roomId,
            @RequestParam(required = false) UUID memberId,
            @RequestParam(required = false) TransferStatus status,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(refundService.listRefunds(roomId, memberId, status, currentUser));
    }

    @GetMapping("/pending")
    public ResponseEntity<List<RefundResponse>> listPendingQueue(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(refundService.listPendingQueue(roomId, currentUser));
    }

    @PostMapping("/{refundId}/verify")
    public ResponseEntity<RefundResponse> verifyRefund(
            @PathVariable UUID roomId,
            @PathVariable UUID refundId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(refundService.verifyRefund(roomId, refundId, currentUser));
    }

    @PostMapping("/{refundId}/reject")
    public ResponseEntity<RefundResponse> rejectRefund(
            @PathVariable UUID roomId,
            @PathVariable UUID refundId,
            @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(refundService.rejectRefund(roomId, refundId, request.reason(), currentUser));
    }

    @PostMapping("/{refundId}/void")
    public ResponseEntity<RefundResponse> voidRefund(
            @PathVariable UUID roomId,
            @PathVariable UUID refundId,
            @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(refundService.voidRefund(roomId, refundId, request.reason(), currentUser));
    }
}
