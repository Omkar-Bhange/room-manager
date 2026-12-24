package com.roommanager.ledger.engine;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.junit.jupiter.api.Test;

import com.roommanager.ledger.engine.SplitCalculator.SplitAllocation;

class SplitCalculatorTest {

    @Test
    void monthlyRentSplitsEquallyAcrossSixMembers() {
        List<UUID> sixMembers = List.of(
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID()
        );

        List<SplitAllocation> splits = SplitCalculator.splitEqually(900_000L, sixMembers);

        assertThat(splits).hasSize(6);
        assertThat(splits).allSatisfy(s -> assertThat(s.shareAmountPaise()).isEqualTo(150_000L));
        assertThat(splits.stream().mapToLong(SplitAllocation::shareAmountPaise).sum()).isEqualTo(900_000L);
    }

    @Test
    void equalSplitDistributesRemainderPaisaExactly() {
        UUID m1 = UUID.randomUUID();
        UUID m2 = UUID.randomUUID();
        UUID m3 = UUID.randomUUID();

        // ₹100.00 ÷ 3 = ₹33.34 + ₹33.33 + ₹33.33
        List<SplitAllocation> splits = SplitCalculator.splitEqually(10_000L, List.of(m1, m2, m3));

        assertThat(splits).containsExactly(
                new SplitAllocation(m1, 3_334L),
                new SplitAllocation(m2, 3_333L),
                new SplitAllocation(m3, 3_333L)
        );
        assertThat(splits.stream().mapToLong(SplitAllocation::shareAmountPaise).sum()).isEqualTo(10_000L);
    }

    @Test
    void electricityBillWithOneAbsentMemberSplitsAcrossFive() {
        List<UUID> fivePresent = List.of(
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(),
                UUID.randomUUID(), UUID.randomUUID()
        );

        List<SplitAllocation> splits = SplitCalculator.splitEqually(120_000L, fivePresent);

        assertThat(splits).hasSize(5);
        assertThat(splits).allSatisfy(s -> assertThat(s.shareAmountPaise()).isEqualTo(24_000L));
    }

    @Test
    void cookingWeeklySplitFourOfFivePresent() {
        List<UUID> fourPresent = List.of(
                UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID()
        );

        List<SplitAllocation> splits = SplitCalculator.splitEqually(200_000L, fourPresent);

        assertThat(splits).hasSize(4);
        assertThat(splits).allSatisfy(s -> assertThat(s.shareAmountPaise()).isEqualTo(50_000L));
    }

    @Test
    void singleMemberParcelSplitAssignsFullAmount() {
        UUID memberSix = UUID.randomUUID();

        List<SplitAllocation> splits = SplitCalculator.singleMemberSplit(9_000L, memberSix);

        assertThat(splits).containsExactly(new SplitAllocation(memberSix, 9_000L));
    }

    @Test
    void customSplitValidatesExactSum() {
        UUID m1 = UUID.randomUUID();
        UUID m2 = UUID.randomUUID();

        List<SplitAllocation> valid = SplitCalculator.validateCustomSplits(
                100_000L,
                Map.of(m1, 60_000L, m2, 40_000L)
        );
        assertThat(valid.stream().mapToLong(SplitAllocation::shareAmountPaise).sum()).isEqualTo(100_000L);

        assertThatThrownBy(() -> SplitCalculator.validateCustomSplits(
                100_000L,
                Map.of(m1, 60_000L, m2, 39_999L)
        )).isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("does not equal");
    }

    @Test
    void rejectsDuplicateMembersOrNonPositiveAmount() {
        UUID m1 = UUID.randomUUID();
        assertThatThrownBy(() -> SplitCalculator.splitEqually(10_000L, List.of(m1, m1)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Duplicate");

        assertThatThrownBy(() -> SplitCalculator.splitEqually(0L, List.of(m1)))
                .isInstanceOf(IllegalArgumentException.class);

        assertThatThrownBy(() -> SplitCalculator.splitEqually(2L, List.of(m1, UUID.randomUUID(), UUID.randomUUID())))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
