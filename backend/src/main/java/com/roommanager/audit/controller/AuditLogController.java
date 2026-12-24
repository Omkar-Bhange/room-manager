package com.roommanager.audit.controller;

import java.util.List;
import java.util.UUID;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.audit.dto.AuditLogResponse;
import com.roommanager.audit.repository.AuditLogRepository;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.room.service.RoomAccessService;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}/audit-logs")
public class AuditLogController {

    private final AuditLogRepository auditLogRepository;
    private final RoomAccessService roomAccessService;

    public AuditLogController(AuditLogRepository auditLogRepository, RoomAccessService roomAccessService) {
        this.auditLogRepository = auditLogRepository;
        this.roomAccessService = roomAccessService;
    }

    @GetMapping
    public ResponseEntity<List<AuditLogResponse>> list(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        return ResponseEntity.ok(
                auditLogRepository.findByRoomIdOrderByCreatedAtDesc(roomId).stream()
                        .map(AuditLogResponse::from)
                        .toList()
        );
    }
}
