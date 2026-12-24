package com.roommanager.audit.service;

import java.util.UUID;

import org.springframework.stereotype.Service;

import com.roommanager.audit.entity.AuditLog;
import com.roommanager.audit.repository.AuditLogRepository;

@Service
public class AuditLogService {

    private final AuditLogRepository auditLogRepository;

    public AuditLogService(AuditLogRepository auditLogRepository) {
        this.auditLogRepository = auditLogRepository;
    }

    public AuditLog record(UUID roomId, UUID actorId, String entityType, UUID entityId, String action, String summary) {
        String safeSummary = summary != null && summary.length() > 1000
                ? summary.substring(0, 997) + "..."
                : summary;
        return auditLogRepository.save(AuditLog.builder()
                .roomId(roomId)
                .actorId(actorId)
                .entityType(entityType)
                .entityId(entityId)
                .action(action)
                .summary(safeSummary)
                .build());
    }
}
