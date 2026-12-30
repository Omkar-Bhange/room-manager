package com.roommanager.ledger.opening.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.OpeningBalanceCategory;
import com.roommanager.ledger.opening.entity.OpeningBalance;

public record OpeningBalanceResponse(
        UUID id,
        UUID roomId,
        UUID memberId,
        String memberName,
        OpeningBalanceCategory category,
        long amountPaise,
        LocalDate asOfDate,
        String billingMonth,
        String note,
        String proofUrl,
        boolean locked,
        boolean confirmedByMember,
        Instant confirmedAt,
        UUID createdBy,
        Instant createdAt,
        Instant updatedAt
) {
    public static OpeningBalanceResponse from(OpeningBalance ob) {
        return new OpeningBalanceResponse(
                ob.getId(),
                ob.getRoomId(),
                ob.getMember().getId(),
                ob.getMember().getName(),
                ob.getCategory(),
                ob.getAmountPaise(),
                ob.getAsOfDate(),
                ob.getBillingMonth(),
                ob.getNote(),
                ob.getProofUrl(),
                ob.isLocked(),
                ob.isConfirmedByMember(),
                ob.getConfirmedAt(),
                ob.getCreatedBy(),
                ob.getCreatedAt(),
                ob.getUpdatedAt()
        );
    }
}
