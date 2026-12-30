package com.roommanager.ledger.transfer.controller;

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
import com.roommanager.ledger.transfer.dto.CategoryTransferResponse;
import com.roommanager.ledger.transfer.dto.CreateCategoryTransferRequest;
import com.roommanager.ledger.transfer.service.CategoryTransferService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/transfers")
public class CategoryTransferController {

    private final CategoryTransferService transferService;

    public CategoryTransferController(CategoryTransferService transferService) {
        this.transferService = transferService;
    }

    @PostMapping
    public ResponseEntity<CategoryTransferResponse> create(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreateCategoryTransferRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(transferService.createTransfer(roomId, request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<CategoryTransferResponse>> list(
            @PathVariable UUID roomId,
            @RequestParam(required = false) UUID memberId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(transferService.listTransfers(roomId, memberId, currentUser));
    }

    @PostMapping("/{transferId}/void")
    public ResponseEntity<CategoryTransferResponse> voidTransfer(
            @PathVariable UUID roomId,
            @PathVariable UUID transferId,
            @Valid @RequestBody ReasonRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(transferService.voidTransfer(roomId, transferId, request.reason(), currentUser));
    }
}
