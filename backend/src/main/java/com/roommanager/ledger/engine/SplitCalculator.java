package com.roommanager.ledger.engine;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Pure integer-paise expense split calculator.
 * Guarantees SUM(shares) === totalAmountPaise with zero floating-point math.
 */
public final class SplitCalculator {

    private SplitCalculator() {
    }

    /**
     * Splits totalAmountPaise equally across selectedMemberIds.
     * Remainder paise are distributed +1 each to the first (total % count) members in list order.
     */
    public static List<SplitAllocation> splitEqually(long totalAmountPaise, List<UUID> selectedMemberIds) {
        if (totalAmountPaise <= 0) {
            throw new IllegalArgumentException("Total amount must be greater than zero paise");
        }
        if (selectedMemberIds == null || selectedMemberIds.isEmpty()) {
            throw new IllegalArgumentException("At least one member must be selected for splitting");
        }

        Set<UUID> seen = new HashSet<>();
        for (UUID memberId : selectedMemberIds) {
            if (memberId == null) {
                throw new IllegalArgumentException("Selected member ID cannot be null");
            }
            if (!seen.add(memberId)) {
                throw new IllegalArgumentException("Duplicate member ID in split selection: " + memberId);
            }
        }

        int count = selectedMemberIds.size();
        if (totalAmountPaise < count) {
            throw new IllegalArgumentException("Total amount in paise must be at least equal to the number of selected members");
        }

        long baseShare = totalAmountPaise / count;
        long remainder = totalAmountPaise % count;

        List<SplitAllocation> allocations = new ArrayList<>(count);
        for (int i = 0; i < count; i++) {
            long share = baseShare + (i < remainder ? 1L : 0L);
            allocations.add(new SplitAllocation(selectedMemberIds.get(i), share));
        }
        return List.copyOf(allocations);
    }

    /**
     * Validates custom member shares and returns them in deterministic order.
     */
    public static List<SplitAllocation> validateCustomSplits(long totalAmountPaise, Map<UUID, Long> customShares) {
        if (totalAmountPaise <= 0) {
            throw new IllegalArgumentException("Total amount must be greater than zero paise");
        }
        if (customShares == null || customShares.isEmpty()) {
            throw new IllegalArgumentException("At least one custom split entry is required");
        }

        Map<UUID, Long> ordered = new LinkedHashMap<>();
        long sum = 0L;
        for (Map.Entry<UUID, Long> entry : customShares.entrySet()) {
            UUID memberId = entry.getKey();
            Long share = entry.getValue();
            if (memberId == null) {
                throw new IllegalArgumentException("Member ID in custom split cannot be null");
            }
            if (share == null || share <= 0) {
                throw new IllegalArgumentException("Every custom split share must be greater than zero paise");
            }
            sum = Math.addExact(sum, share);
            ordered.put(memberId, share);
        }

        if (sum != totalAmountPaise) {
            throw new IllegalArgumentException(
                    "Sum of custom split shares (" + sum + ") does not equal total amount (" + totalAmountPaise + ")"
            );
        }

        List<SplitAllocation> allocations = new ArrayList<>(ordered.size());
        for (Map.Entry<UUID, Long> entry : ordered.entrySet()) {
            allocations.add(new SplitAllocation(entry.getKey(), entry.getValue()));
        }
        return List.copyOf(allocations);
    }

    /**
     * Assigns the entire amount to a single member (e.g. Member #6 daily parcel).
     */
    public static List<SplitAllocation> singleMemberSplit(long totalAmountPaise, UUID memberId) {
        if (memberId == null) {
            throw new IllegalArgumentException("Member ID cannot be null");
        }
        return splitEqually(totalAmountPaise, List.of(memberId));
    }

    public record SplitAllocation(UUID memberId, long shareAmountPaise) {
    }
}
