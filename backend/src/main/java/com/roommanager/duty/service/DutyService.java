package com.roommanager.duty.service;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.duty.dto.DutyBoardResponse;
import com.roommanager.duty.dto.DutyBoardResponse.DutyLogDto;
import com.roommanager.duty.dto.DutyBoardResponse.QueueMemberDto;
import com.roommanager.duty.entity.DutyLog;
import com.roommanager.duty.entity.DutyQueueEntry;
import com.roommanager.duty.repository.DutyLogRepository;
import com.roommanager.duty.repository.DutyQueueRepository;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class DutyService {

    private final DutyQueueRepository queueRepository;
    private final DutyLogRepository logRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final NotificationService notificationService;

    public DutyService(
            DutyQueueRepository queueRepository,
            DutyLogRepository logRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            NotificationService notificationService
    ) {
        this.queueRepository = queueRepository;
        this.logRepository = logRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.notificationService = notificationService;
    }

    @Transactional
    public DutyBoardResponse getBoard(UUID roomId, String rawType, AuthenticatedUser currentUser) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        String dutyType = normalizeType(rawType);
        List<DutyQueueEntry> queue = ensureAndSyncQueue(roomId, dutyType);
        return toResponse(roomId, dutyType, queue);
    }

    @Transactional
    public DutyBoardResponse markDone(UUID roomId, String rawType, String note, LocalDate dutyDate, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        String dutyType = normalizeType(rawType);
        List<DutyQueueEntry> queue = ensureAndSyncQueue(roomId, dutyType);
        if (queue.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "No active members in the duty queue");
        }

        DutyQueueEntry head = queue.getFirst();
        requireTurnOwnerOrManager(actor, head.getMember(), dutyType);

        queue.removeFirst();
        queue.add(head);
        renumber(queue);
        queueRepository.saveAll(queue);

        LocalDate date = dutyDate != null ? dutyDate : defaultDueDate(dutyType);
        logRepository.save(DutyLog.builder()
                .roomId(roomId)
                .dutyType(dutyType)
                .scheduledMember(head.getMember())
                .actualMember(head.getMember())
                .dutyDate(date)
                .status("DONE")
                .note(cleanNote(note))
                .markedBy(currentUser.id())
                .build());

        DutyQueueEntry next = queue.getFirst();
        if (!next.getMember().getId().equals(head.getMember().getId())) {
            notificationService.notifyUser(
                    roomId,
                    next.getMember().getUserId(),
                    "DUTY_TURN",
                    label(dutyType) + " duty turn",
                    head.getMember().getName() + " completed " + label(dutyType).toLowerCase(Locale.ROOT)
                            + " duty. You are next!",
                    next.getId()
            );
        }

        return toResponse(roomId, dutyType, queue);
    }

    /**
     * Marks the current turn member absent and lets the next person in queue cover today's turn.
     * Fair default (moveAbsentToBack=false): the covering roommate moves to the back, and the absent
     * person stays next in queue so nobody permanently skips their turn.
     */
    @Transactional
    public DutyBoardResponse skipAbsent(
            UUID roomId,
            String rawType,
            boolean moveAbsentToBack,
            String note,
            LocalDate dutyDate,
            AuthenticatedUser currentUser
    ) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        String dutyType = normalizeType(rawType);
        List<DutyQueueEntry> queue = ensureAndSyncQueue(roomId, dutyType);
        if (queue.size() < 2) {
            throw new ApiException(HttpStatus.CONFLICT, "Need at least 2 members in the queue to reassign");
        }

        DutyQueueEntry absent = queue.get(0);
        requireTurnOwnerOrManager(actor, absent.getMember(), dutyType);
        DutyQueueEntry cover = queue.get(1);

        if (moveAbsentToBack) {
            // Both absent and cover move behind? No: absent moves to back, cover stays?
            // Actually if absent skips to back, cover completes today and goes behind absent or next!
            queue.remove(0);
            queue.add(absent);
        } else {
            // Fair default: cover takes today's turn & goes to back; absent stays #1 for next turn!
            queue.remove(1);
            queue.add(cover);
        }
        renumber(queue);
        queueRepository.saveAll(queue);

        LocalDate date = dutyDate != null ? dutyDate : defaultDueDate(dutyType);
        String finalNote = cleanNote(note);
        if (finalNote == null) {
            finalNote = absent.getMember().getName() + " absent — covered by " + cover.getMember().getName();
        }
        logRepository.save(DutyLog.builder()
                .roomId(roomId)
                .dutyType(dutyType)
                .scheduledMember(absent.getMember())
                .actualMember(cover.getMember())
                .dutyDate(date)
                .status("SKIPPED_ABSENT")
                .note(finalNote)
                .markedBy(currentUser.id())
                .build());

        notificationService.notifyUser(
                roomId,
                cover.getMember().getUserId(),
                "DUTY_COVER",
                label(dutyType) + " duty reassigned to you",
                absent.getMember().getName() + " is absent. Please cover " + label(dutyType).toLowerCase(Locale.ROOT)
                        + " duty.",
                cover.getId()
        );

        return toResponse(roomId, dutyType, queue);
    }

    @Transactional
    public DutyBoardResponse reorderQueue(UUID roomId, String rawType, List<UUID> orderedMemberIds, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());
        String dutyType = normalizeType(rawType);
        List<DutyQueueEntry> queue = ensureAndSyncQueue(roomId, dutyType);
        if (orderedMemberIds == null || orderedMemberIds.size() != queue.size()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Ordered list must include every active member in the queue");
        }

        List<DutyQueueEntry> reordered = new ArrayList<>(queue.size());
        Set<UUID> seen = new HashSet<>();
        for (UUID memberId : orderedMemberIds) {
            if (!seen.add(memberId)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Duplicate member ID in duty queue order");
            }
            DutyQueueEntry match = queue.stream()
                    .filter(q -> q.getMember().getId().equals(memberId))
                    .findFirst()
                    .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, "Member not found in duty queue: " + memberId));
            reordered.add(match);
        }
        renumber(reordered);
        queueRepository.saveAll(reordered);
        return toResponse(roomId, dutyType, reordered);
    }

    private List<DutyQueueEntry> ensureAndSyncQueue(UUID roomId, String dutyType) {
        List<DutyQueueEntry> existing = new ArrayList<>(queueRepository.findQueue(roomId, dutyType));
        List<Member> activeMembers = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);

        Set<UUID> presentIds = new HashSet<>();
        for (DutyQueueEntry q : existing) {
            presentIds.add(q.getMember().getId());
        }

        boolean changed = false;
        int nextPos = existing.size();
        for (Member m : activeMembers) {
            if (!presentIds.contains(m.getId())) {
                existing.add(DutyQueueEntry.builder()
                        .roomId(roomId)
                        .dutyType(dutyType)
                        .member(m)
                        .position(nextPos++)
                        .active(true)
                        .build());
                changed = true;
            }
        }
        // Filter out archived members cleanly
        existing.removeIf(q -> !q.getMember().isActive());
        if (changed) {
            renumber(existing);
            queueRepository.saveAll(existing);
        }
        return existing;
    }

    private DutyBoardResponse toResponse(UUID roomId, String dutyType, List<DutyQueueEntry> queue) {
        List<QueueMemberDto> dtoQueue = queue.stream()
                .map(q -> new QueueMemberDto(q.getMember().getId(), q.getMember().getName(), q.getMember().getPhone(), q.getPosition()))
                .toList();
        QueueMemberDto current = dtoQueue.isEmpty() ? null : dtoQueue.getFirst();

        List<DutyLogDto> logs = logRepository.findRecent(roomId, dutyType).stream()
                .limit(15)
                .map(l -> new DutyLogDto(
                        l.getId(),
                        l.getScheduledMember().getName(),
                        l.getActualMember() != null ? l.getActualMember().getName() : null,
                        l.getDutyDate(),
                        l.getStatus(),
                        l.getNote(),
                        l.getCreatedAt()
                ))
                .toList();

        String scheduleLabel = "WATER".equals(dutyType) ? "Every day" : "Every Sunday";
        return new DutyBoardResponse(dutyType, scheduleLabel, defaultDueDate(dutyType), current, dtoQueue, logs);
    }

    private static LocalDate defaultDueDate(String dutyType) {
        LocalDate today = LocalDate.now();
        if ("GARBAGE".equals(dutyType)) {
            return today.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        }
        return today;
    }

    private static void renumber(List<DutyQueueEntry> queue) {
        for (int i = 0; i < queue.size(); i++) {
            queue.get(i).setPosition(i);
        }
    }

    private static String normalizeType(String raw) {
        String upper = raw == null ? "" : raw.trim().toUpperCase(Locale.ROOT);
        if (!"WATER".equals(upper) && !"GARBAGE".equals(upper)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Duty type must be WATER or GARBAGE");
        }
        return upper;
    }

    private static void requireTurnOwnerOrManager(Member actor, Member assignedMember, String dutyType) {
        boolean isManager = actor.getRole() == MemberRole.MANAGER;
        boolean isOwner = actor.getId().equals(assignedMember.getId());
        if (!isManager && !isOwner) {
            throw new ApiException(
                    HttpStatus.FORBIDDEN,
                    "Only " + assignedMember.getName() + " or the room Manager can update this "
                            + label(dutyType).toLowerCase(Locale.ROOT) + " duty turn"
            );
        }
    }

    private static String label(String dutyType) {
        return "WATER".equals(dutyType) ? "Water" : "Garbage";
    }

    private static String cleanNote(String note) {
        return note == null || note.isBlank() ? null : note.trim();
    }
}
