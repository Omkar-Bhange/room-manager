package com.roommanager.ledger.transfer.service;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.transfer.dto.CategoryTransferResponse;
import com.roommanager.ledger.transfer.dto.CreateCategoryTransferRequest;
import com.roommanager.ledger.transfer.entity.CategoryTransfer;
import com.roommanager.ledger.transfer.repository.CategoryTransferRepository;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class CategoryTransferService {

    private final CategoryTransferRepository transferRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;
    private final NotificationService notificationService;

    public CategoryTransferService(
            CategoryTransferRepository transferRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService,
            NotificationService notificationService
    ) {
        this.transferRepository = transferRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
        this.notificationService = notificationService;
    }

    @Transactional
    public CategoryTransferResponse createTransfer(
            UUID roomId,
            CreateCategoryTransferRequest request,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        if (request.fromBucket() == request.toBucket()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Source and destination accounts must be different");
        }

        Member member = memberRepository.findByIdAndRoomId(request.memberId(), roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));

        LocalDate transferDate = request.transferDate() != null ? request.transferDate() : LocalDate.now();
        String defaultMonth = BillingMonthUtil.fromDate(transferDate);
        String fromMonth;
        String toMonth;
        try {
            fromMonth = BillingMonthUtil.normalizeOrDefault(request.fromMonth(), defaultMonth);
            toMonth = BillingMonthUtil.normalizeOrDefault(request.toMonth(), defaultMonth);
        } catch (IllegalArgumentException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, ex.getMessage());
        }

        CategoryTransfer transfer = CategoryTransfer.builder()
                .roomId(roomId)
                .member(member)
                .fromBucket(request.fromBucket())
                .toBucket(request.toBucket())
                .amountPaise(request.amountPaise())
                .fromMonth(fromMonth)
                .toMonth(toMonth)
                .transferDate(transferDate)
                .note(request.note())
                .status(ExpenseStatus.ACTIVE)
                .createdBy(currentUser.id())
                .build();
        transfer = transferRepository.save(transfer);

        String formatted = MoneyFormatter.formatInr(transfer.getAmountPaise());
        auditLogService.record(
                roomId,
                currentUser.id(),
                "TRANSFER",
                transfer.getId(),
                "CREATED",
                "Transferred " + formatted + " for " + member.getName()
                        + " from " + transfer.getFromBucket().label()
                        + " [" + fromMonth + "] to " + transfer.getToBucket().label()
                        + " [" + toMonth + "]. Note: " + transfer.getNote()
        );

        if (!currentUser.id().equals(member.getUserId())) {
            notificationService.notifyUser(
                    roomId,
                    member.getUserId(),
                    "CATEGORY_TRANSFER",
                    "Account transfer recorded",
                    formatted + " moved from " + transfer.getFromBucket().label()
                            + " to " + transfer.getToBucket().label() + ". Note: " + transfer.getNote(),
                    transfer.getId()
            );
        }

        return CategoryTransferResponse.from(transfer);
    }

    @Transactional(readOnly = true)
    public List<CategoryTransferResponse> listTransfers(
            UUID roomId,
            UUID memberId,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        List<CategoryTransfer> rows = memberId == null
                ? transferRepository.findByRoomIdWithMember(roomId)
                : transferRepository.findByRoomIdAndMemberIdWithMember(roomId, memberId);
        return rows.stream().map(CategoryTransferResponse::from).toList();
    }

    @Transactional
    public CategoryTransferResponse voidTransfer(
            UUID roomId,
            UUID transferId,
            String reason,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        CategoryTransfer transfer = transferRepository.findByIdAndRoomIdWithMember(transferId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Transfer not found in this room"));

        if (transfer.getStatus() == ExpenseStatus.VOIDED) {
            throw new ApiException(HttpStatus.CONFLICT, "This transfer is already voided");
        }

        transfer.setStatus(ExpenseStatus.VOIDED);
        transfer.setVoidReason(reason);
        transfer.setVoidedAt(Instant.now());
        transfer.setVoidedBy(currentUser.id());
        transfer = transferRepository.save(transfer);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "TRANSFER",
                transfer.getId(),
                "VOIDED",
                "Voided transfer of " + MoneyFormatter.formatInr(transfer.getAmountPaise())
                        + " (" + transfer.getFromBucket().label() + " → " + transfer.getToBucket().label()
                        + ") for " + transfer.getMember().getName() + ". Reason: " + reason
        );

        notificationService.notifyUser(
                roomId,
                transfer.getMember().getUserId(),
                "CATEGORY_TRANSFER_VOIDED",
                "Account transfer voided",
                "Transfer of " + MoneyFormatter.formatInr(transfer.getAmountPaise())
                        + " (" + transfer.getFromBucket().label() + " → " + transfer.getToBucket().label()
                        + ") was voided. Reason: " + reason,
                transfer.getId()
        );

        return CategoryTransferResponse.from(transfer);
    }
}
