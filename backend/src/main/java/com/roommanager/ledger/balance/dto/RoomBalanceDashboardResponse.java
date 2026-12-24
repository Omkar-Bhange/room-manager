package com.roommanager.ledger.balance.dto;

import java.util.List;
import java.util.UUID;

public record RoomBalanceDashboardResponse(
        UUID roomId,
        String roomName,
        String currency,
        long totalToCollectPaise,
        long totalAdvanceCreditPaise,
        long netRoomPositionPaise,
        long totalPendingPaymentsPaise,
        long totalPendingRefundsPaise,
        List<MemberBalanceResponse> members
) {
}
