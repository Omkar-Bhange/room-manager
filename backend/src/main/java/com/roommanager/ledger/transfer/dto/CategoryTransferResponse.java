package com.roommanager.ledger.transfer.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.transfer.entity.CategoryTransfer;

public record CategoryTransferResponse(
        UUID id,
        UUID roomId,
        UUID memberId,
        String memberName,
        AccountBucket fromBucket,
        AccountBucket toBucket,
        long amountPaise,
        String fromMonth,
        String toMonth,
        LocalDate transferDate,
        String note,
        ExpenseStatus status,
        String voidReason,
        Instant voidedAt,
        UUID createdBy,
        Instant createdAt
) {
    public static CategoryTransferResponse from(CategoryTransfer t) {
        return new CategoryTransferResponse(
                t.getId(),
                t.getRoomId(),
                t.getMember().getId(),
                t.getMember().getName(),
                t.getFromBucket(),
                t.getToBucket(),
                t.getAmountPaise(),
                t.getFromMonth(),
                t.getToMonth(),
                t.getTransferDate(),
                t.getNote(),
                t.getStatus(),
                t.getVoidReason(),
                t.getVoidedAt(),
                t.getCreatedBy(),
                t.getCreatedAt()
        );
    }
}
