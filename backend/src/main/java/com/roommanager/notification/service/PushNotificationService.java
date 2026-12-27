package com.roommanager.notification.service;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.DisposableBean;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.AndroidNotification;
import com.google.firebase.messaging.BatchResponse;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.MessagingErrorCode;
import com.google.firebase.messaging.MulticastMessage;
import com.google.firebase.messaging.Notification;
import com.google.firebase.messaging.SendResponse;
import com.roommanager.notification.entity.DeviceToken;
import com.roommanager.notification.repository.DeviceTokenRepository;

/**
 * Firebase Cloud Messaging push notification dispatcher.
 * Gracefully disables itself when FIREBASE_SERVICE_ACCOUNT_JSON is blank so local dev
 * and tests run with zero errors.
 */
@Service
public class PushNotificationService implements DisposableBean {

    private static final Logger log = LoggerFactory.getLogger(PushNotificationService.class);
    private static final String APP_NAME = "roomledger-fcm";
    public static final String ANDROID_CHANNEL_ID = "roomledger_alerts";

    private final DeviceTokenRepository deviceTokenRepository;
    private final FirebaseApp firebaseApp;
    private final ExecutorService executor;

    public PushNotificationService(
            DeviceTokenRepository deviceTokenRepository,
            @Value("${app.fcm.service-account-json:}") String serviceAccountJson
    ) {
        this.deviceTokenRepository = deviceTokenRepository;
        this.firebaseApp = initFirebaseApp(serviceAccountJson);
        this.executor = this.firebaseApp != null
                ? Executors.newSingleThreadExecutor(r -> {
                    Thread t = new Thread(r, "fcm-dispatcher");
                    t.setDaemon(true);
                    return t;
                })
                : null;
    }

    private FirebaseApp initFirebaseApp(String serviceAccountJson) {
        if (serviceAccountJson == null || serviceAccountJson.isBlank()) {
            log.info("FCM push disabled (set FIREBASE_SERVICE_ACCOUNT_JSON to enable mobile notification tray pushes)");
            return null;
        }
        try {
            for (FirebaseApp existing : FirebaseApp.getApps()) {
                if (APP_NAME.equals(existing.getName())) {
                    log.info("FCM push enabled (reusing existing FirebaseApp '{}')", APP_NAME);
                    return existing;
                }
            }
            String trimmed = serviceAccountJson.trim();
            GoogleCredentials credentials = GoogleCredentials.fromStream(
                    new ByteArrayInputStream(trimmed.getBytes(StandardCharsets.UTF_8))
            );
            FirebaseOptions options = FirebaseOptions.builder()
                    .setCredentials(credentials)
                    .build();
            FirebaseApp app = FirebaseApp.initializeApp(options, APP_NAME);
            log.info("FCM push enabled successfully");
            return app;
        } catch (IOException | RuntimeException ex) {
            log.error("Failed to initialize Firebase Admin SDK — continuing with in-app notifications only: {}", ex.getMessage());
            return null;
        }
    }

    public boolean isConfigured() {
        return firebaseApp != null;
    }

    public void sendToUser(UUID userId, String type, String title, String body, UUID referenceId) {
        if (firebaseApp == null || userId == null) {
            return;
        }
        Runnable task = () -> executor.submit(() -> dispatchSafely(userId, type, title, body, referenceId));
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    task.run();
                }
            });
        } else {
            task.run();
        }
    }

    private void dispatchSafely(UUID userId, String type, String title, String body, UUID referenceId) {
        try {
            List<DeviceToken> tokens = deviceTokenRepository.findByUserId(userId);
            if (tokens.isEmpty()) {
                return;
            }
            List<String> fcmTokens = tokens.stream().map(DeviceToken::getFcmToken).toList();

            MulticastMessage.Builder builder = MulticastMessage.builder()
                    .addAllTokens(fcmTokens)
                    .setNotification(Notification.builder()
                            .setTitle(title)
                            .setBody(body)
                            .build())
                    .setAndroidConfig(AndroidConfig.builder()
                            .setPriority(AndroidConfig.Priority.HIGH)
                            .setNotification(AndroidNotification.builder()
                                    .setChannelId(ANDROID_CHANNEL_ID)
                                    .setSound("default")
                                    .build())
                            .build())
                    .putData("type", type != null ? type : "GENERAL");

            if (referenceId != null) {
                builder.putData("referenceId", referenceId.toString());
            }

            BatchResponse response = FirebaseMessaging.getInstance(firebaseApp)
                    .sendEachForMulticast(builder.build());

            List<UUID> staleIds = new ArrayList<>();
            List<SendResponse> responses = response.getResponses();
            for (int i = 0; i < responses.size(); i++) {
                SendResponse sr = responses.get(i);
                if (!sr.isSuccessful() && sr.getException() != null) {
                    MessagingErrorCode code = sr.getException().getMessagingErrorCode();
                    if (code == MessagingErrorCode.UNREGISTERED || code == MessagingErrorCode.INVALID_ARGUMENT) {
                        staleIds.add(tokens.get(i).getId());
                    } else {
                        log.warn("FCM send failed for user={} device={}: {} ({})",
                                userId, tokens.get(i).getId(), sr.getException().getMessage(), code);
                    }
                }
            }

            if (!staleIds.isEmpty()) {
                deviceTokenRepository.deleteAllById(staleIds);
                log.info("Removed {} stale FCM token(s) for user={}", staleIds.size(), userId);
            }
            log.info("Sent FCM push [{}] to user={}: success={} failure={}",
                    type, userId, response.getSuccessCount(), response.getFailureCount());
        } catch (FirebaseMessagingException ex) {
            log.warn("FCM batch dispatch error for user={}: {}", userId, ex.getMessage());
        } catch (RuntimeException ex) {
            log.warn("Unexpected FCM dispatch error for user={}: {}", userId, ex.getMessage());
        }
    }

    @Override
    public void destroy() {
        if (executor != null) {
            executor.shutdownNow();
        }
    }
}
