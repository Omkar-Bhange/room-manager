package com.roommanager.audit.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.audit.entity.AuditLog;

public record AuditLogResponse(
        UUID id,
        UUID roomId,
        UUID actorId,
        String entityType,
        UUID entityId,
        String action,
        String summary,
        Instant createdAt
) {
    public static AuditLogResponse from(AuditLog log) {
        return new AuditLogResponse(
                log.getId(),
                log.getRoomId(),
                log.getActorId(),
                log.getEntityType(),
                log.getEntityId(),
                log.getAction(),
                log.getSummary(),
                log.getCreatedAt()
        );
    }
}
