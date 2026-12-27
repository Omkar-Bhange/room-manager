package com.roommanager.duty.controller;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.duty.dto.DutyBoardResponse;
import com.roommanager.duty.service.DutyService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/duties/{dutyType}")
public class DutyController {

    private final DutyService dutyService;

    public DutyController(DutyService dutyService) {
        this.dutyService = dutyService;
    }

    @GetMapping
    public ResponseEntity<DutyBoardResponse> getBoard(
            @PathVariable UUID roomId,
            @PathVariable String dutyType,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(dutyService.getBoard(roomId, dutyType, currentUser));
    }

    @PostMapping("/done")
    public ResponseEntity<DutyBoardResponse> markDone(
            @PathVariable UUID roomId,
            @PathVariable String dutyType,
            @RequestBody(required = false) MarkDutyRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(dutyService.markDone(
                roomId,
                dutyType,
                request != null ? request.note() : null,
                request != null ? request.dutyDate() : null,
                currentUser
        ));
    }

    @PostMapping("/skip-absent")
    public ResponseEntity<DutyBoardResponse> skipAbsent(
            @PathVariable UUID roomId,
            @PathVariable String dutyType,
            @RequestBody(required = false) SkipDutyRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(dutyService.skipAbsent(
                roomId,
                dutyType,
                request != null && Boolean.TRUE.equals(request.moveAbsentToBack()),
                request != null ? request.note() : null,
                request != null ? request.dutyDate() : null,
                currentUser
        ));
    }

    @PutMapping("/order")
    public ResponseEntity<DutyBoardResponse> reorder(
            @PathVariable UUID roomId,
            @PathVariable String dutyType,
            @RequestBody List<UUID> orderedMemberIds,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(dutyService.reorderQueue(roomId, dutyType, orderedMemberIds, currentUser));
    }

    public record MarkDutyRequest(String note, LocalDate dutyDate) {
    }

    public record SkipDutyRequest(Boolean moveAbsentToBack, String note, LocalDate dutyDate) {
    }
}
