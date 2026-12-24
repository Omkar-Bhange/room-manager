package com.roommanager.ledger.opening.service;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.opening.dto.CreateOpeningBalanceRequest;
import com.roommanager.ledger.opening.dto.OpeningBalanceResponse;
import com.roommanager.ledger.opening.dto.UpdateOpeningBalanceRequest;
import com.roommanager.ledger.opening.entity.OpeningBalance;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class OpeningBalanceService {

    private final OpeningBalanceRepository openingBalanceRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;
    private final NotificationService notificationService;

    public OpeningBalanceService(
            OpeningBalanceRepository openingBalanceRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService,
            NotificationService notificationService
    ) {
        this.openingBalanceRepository = openingBalanceRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
        this.notificationService = notificationService;
    }

    @Transactional
    public OpeningBalanceResponse create(
            UUID roomId,
            CreateOpeningBalanceRequest request,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Member member = memberRepository.findByIdAndRoomId(request.memberId(), roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));

        OpeningBalance openingBalance = OpeningBalance.builder()
                .roomId(roomId)
                .member(member)
                .category(request.category())
                .amountPaise(request.amountPaise())
                .asOfDate(request.asOfDate())
                .note(request.note())
                .proofUrl(request.proofUrl())
                .locked(false)
                .confirmedByMember(false)
                .createdBy(currentUser.id())
                .build();
        openingBalance = openingBalanceRepository.save(openingBalance);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "OPENING_BALANCE",
                openingBalance.getId(),
                "CREATED",
                "Set opening balance for " + member.getName() + " (" + openingBalance.getCategory() + "): "
                        + MoneyFormatter.formatInr(openingBalance.getAmountPaise()) + " — " + openingBalance.getNote()
        );

        String signLabel = openingBalance.getAmountPaise() >= 0 ? "due" : "advance credit";
        notificationService.notifyUser(
                roomId,
                member.getUserId(),
                "OPENING_BALANCE_SET",
                "Opening balance added",
                "Opening balance of " + MoneyFormatter.formatInr(Math.abs(openingBalance.getAmountPaise()))
                        + " (" + signLabel + ") as of " + openingBalance.getAsOfDate()
                        + ". Tap to review & confirm.",
                openingBalance.getId()
        );

        return OpeningBalanceResponse.from(openingBalance);
    }

    @Transactional(readOnly = true)
    public List<OpeningBalanceResponse> list(UUID roomId, UUID memberId, AuthenticatedUser currentUser) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        List<OpeningBalance> rows = memberId == null
                ? openingBalanceRepository.findByRoomIdWithMember(roomId)
                : openingBalanceRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
        return rows.stream().map(OpeningBalanceResponse::from).toList();
    }

    @Transactional
    public OpeningBalanceResponse update(
            UUID roomId,
            UUID openingBalanceId,
            UpdateOpeningBalanceRequest request,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        OpeningBalance ob = findInRoom(roomId, openingBalanceId);

        if (ob.isLocked()) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "This opening balance is locked and cannot be edited. Record an adjustment entry instead."
            );
        }

        long oldAmount = ob.getAmountPaise();
        if (request.category() != null) {
            ob.setCategory(request.category());
        }
        if (request.amountPaise() != null) {
            ob.setAmountPaise(request.amountPaise());
        }
        if (request.asOfDate() != null) {
            ob.setAsOfDate(request.asOfDate());
        }
        if (request.note() != null) {
            ob.setNote(request.note());
        }
        if (request.proofUrl() != null) {
            ob.setProofUrl(request.proofUrl());
        }
        ob = openingBalanceRepository.save(ob);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "OPENING_BALANCE",
                ob.getId(),
                "UPDATED",
                "Updated opening balance for " + ob.getMember().getName() + " from "
                        + MoneyFormatter.formatInr(oldAmount) + " to "
                        + MoneyFormatter.formatInr(ob.getAmountPaise())
        );

        return OpeningBalanceResponse.from(ob);
    }

    @Transactional
    public OpeningBalanceResponse confirmByMember(
            UUID roomId,
            UUID openingBalanceId,
            AuthenticatedUser currentUser
    ) {
        Member currentMember = roomAccessService.requireActiveMember(roomId, currentUser.id());
        OpeningBalance ob = findInRoom(roomId, openingBalanceId);

        if (!ob.getMember().getId().equals(currentMember.getId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "You can only confirm your own opening balance");
        }
        if (ob.isConfirmedByMember()) {
            return OpeningBalanceResponse.from(ob);
        }

        ob.setConfirmedByMember(true);
        ob.setConfirmedAt(Instant.now());
        ob.setLocked(true);
        ob = openingBalanceRepository.save(ob);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "OPENING_BALANCE",
                ob.getId(),
                "CONFIRMED",
                currentMember.getName() + " confirmed and locked opening balance of "
                        + MoneyFormatter.formatInr(ob.getAmountPaise())
        );

        return OpeningBalanceResponse.from(ob);
    }

    @Transactional
    public OpeningBalanceResponse lock(
            UUID roomId,
            UUID openingBalanceId,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        OpeningBalance ob = findInRoom(roomId, openingBalanceId);

        if (ob.isLocked()) {
            return OpeningBalanceResponse.from(ob);
        }

        ob.setLocked(true);
        ob = openingBalanceRepository.save(ob);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "OPENING_BALANCE",
                ob.getId(),
                "LOCKED",
                "Manager locked opening balance for " + ob.getMember().getName() + " ("
                        + MoneyFormatter.formatInr(ob.getAmountPaise()) + ")"
        );

        return OpeningBalanceResponse.from(ob);
    }

    private OpeningBalance findInRoom(UUID roomId, UUID openingBalanceId) {
        return openingBalanceRepository.findByIdAndRoomIdWithMember(openingBalanceId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Opening balance entry not found"));
    }
}
