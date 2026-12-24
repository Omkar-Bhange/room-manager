package com.roommanager.ledger.balance.dto;

import java.util.UUID;

import com.roommanager.ledger.engine.MemberLedgerSummary;
import com.roommanager.ledger.model.MemberRole;

public record MemberBalanceResponse(
        UUID memberId,
        String name,
        MemberRole role,
        boolean inCookingGroup,
        boolean usesDailyParcel,
        boolean active,
        MemberLedgerSummary summary
) {
}
