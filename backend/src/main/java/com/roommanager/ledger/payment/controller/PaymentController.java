package com.roommanager.ledger.payment.controller;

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
import com.roommanager.ledger.payment.dto.CreatePaymentRequest;
import com.roommanager.ledger.payment.dto.PaymentResponse;
import com.roommanager.ledger.payment.service.PaymentService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/payments")
public class PaymentController {

    private final PaymentService paymentService;

    public PaymentController(PaymentService paymentService) {
        this.paymentService = paymentService;
    }

    @PostMapping
    public ResponseEntity<PaymentResponse> createPayment(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreatePaymentRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(paymentService.createPayment(roomId, request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<PaymentResponse>> listPayments(
            @PathVariable UUID roomId,
            @RequestParam(required = false) UUID memberId,
            @RequestParam(required = false) TransferStatus status,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(paymentService.listPayments(roomId, memberId, status, currentUser));
    }

    @GetMapping("/pending")
    public ResponseEntity<List<PaymentResponse>> listPendingQueue(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(paymentService.listPendingQueue(roomId, currentUser));
    }

    @PostMapping("/{paymentId}/verify")
    public ResponseEntity<PaymentResponse> verifyPayment(
            @PathVariable UUID roomId,
            @PathVariable UUID paymentId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(paymentService.verifyPayment(roomId, paymentId, currentUser));
    }

    @PostMapping("/{paymentId}/reject")
    public ResponseEntity<PaymentResponse> rejectPayment(
            @PathVariable UUID roomId,
            @PathVariable UUID paymentId,
            @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(paymentService.rejectPayment(roomId, paymentId, request.reason(), currentUser));
    }

    @PostMapping("/{paymentId}/void")
    public ResponseEntity<PaymentResponse> voidPayment(
            @PathVariable UUID roomId,
            @PathVariable UUID paymentId,
            @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(paymentService.voidPayment(roomId, paymentId, request.reason(), currentUser));
    }
}
