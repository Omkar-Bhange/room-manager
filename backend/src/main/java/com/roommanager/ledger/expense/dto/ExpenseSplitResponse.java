package com.roommanager.ledger.expense.dto;

import java.util.UUID;

import com.roommanager.ledger.expense.entity.ExpenseSplit;

public record ExpenseSplitResponse(
        UUID id,
        UUID memberId,
        String memberName,
        long shareAmountPaise
) {
    public static ExpenseSplitResponse from(ExpenseSplit split) {
        return new ExpenseSplitResponse(
                split.getId(),
                split.getMember().getId(),
                split.getMember().getName(),
                split.getShareAmountPaise()
        );
    }
}
