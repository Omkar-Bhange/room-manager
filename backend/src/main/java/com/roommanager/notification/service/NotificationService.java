package com.roommanager.notification.service;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.common.error.ApiException;
import com.roommanager.notification.dto.NotificationResponse;
import com.roommanager.notification.entity.Notification;
import com.roommanager.notification.repository.NotificationRepository;

@Service
public class NotificationService {

    private final NotificationRepository notificationRepository;
    private final PushNotificationService pushNotificationService;

    public NotificationService(
            NotificationRepository notificationRepository,
            PushNotificationService pushNotificationService
    ) {
        this.notificationRepository = notificationRepository;
        this.pushNotificationService = pushNotificationService;
    }

    public void notifyUser(UUID roomId, UUID recipientUserId, String type, String title, String body, UUID referenceId) {
        if (recipientUserId == null) {
            return; // Member slot hasn't linked a user account yet
        }
        String safeTitle = truncate(title, 150);
        String safeBody = truncate(body, 500);
        notificationRepository.save(Notification.builder()
                .roomId(roomId)
                .userId(recipientUserId)
                .type(type)
                .title(safeTitle)
                .body(safeBody)
                .referenceId(referenceId)
                .read(false)
                .build());
        pushNotificationService.sendToUser(recipientUserId, type, safeTitle, safeBody, referenceId);
    }

    @Transactional(readOnly = true)
    public List<NotificationResponse> listForUser(UUID userId, boolean unreadOnly) {
        List<Notification> rows = unreadOnly
                ? notificationRepository.findByUserIdAndReadFalseOrderByCreatedAtDesc(userId)
                : notificationRepository.findByUserIdOrderByCreatedAtDesc(userId);
        return rows.stream().map(NotificationResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public long unreadCount(UUID userId) {
        return notificationRepository.countByUserIdAndReadFalse(userId);
    }

    @Transactional
    public NotificationResponse markRead(UUID userId, UUID notificationId) {
        Notification notification = notificationRepository.findByIdAndUserId(notificationId, userId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Notification not found"));
        if (!notification.isRead()) {
            notification.setRead(true);
            notification = notificationRepository.save(notification);
        }
        return NotificationResponse.from(notification);
    }

    @Transactional
    public int markAllRead(UUID userId) {
        return notificationRepository.markAllReadByUserId(userId);
    }

    private static String truncate(String value, int maxLen) {
        if (value == null) {
            return "";
        }
        return value.length() > maxLen ? value.substring(0, maxLen - 3) + "..." : value;
    }
}
