package com.roommanager.notification.dto;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.notification.entity.Notification;

public record NotificationResponse(
        UUID id,
        UUID roomId,
        String type,
        String title,
        String body,
        UUID referenceId,
        boolean read,
        Instant createdAt
) {
    public static NotificationResponse from(Notification n) {
        return new NotificationResponse(
                n.getId(),
                n.getRoomId(),
                n.getType(),
                n.getTitle(),
                n.getBody(),
                n.getReferenceId(),
                n.isRead(),
                n.getCreatedAt()
        );
    }
}
