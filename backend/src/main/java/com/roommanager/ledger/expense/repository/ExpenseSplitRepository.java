package com.roommanager.ledger.expense.repository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.expense.entity.ExpenseSplit;

public interface ExpenseSplitRepository extends JpaRepository<ExpenseSplit, UUID> {

    @Query("""
            SELECT s FROM ExpenseSplit s
            JOIN FETCH s.member
            JOIN FETCH s.expense
            WHERE s.expense.id IN :expenseIds
            ORDER BY s.member.joinedAt ASC
            """)
    List<ExpenseSplit> findByExpenseIdsWithMember(@Param("expenseIds") Collection<UUID> expenseIds);

    @Query("""
            SELECT s FROM ExpenseSplit s
            JOIN FETCH s.member
            JOIN FETCH s.expense
            WHERE s.roomId = :roomId
            """)
    List<ExpenseSplit> findByRoomIdWithExpenseAndMember(@Param("roomId") UUID roomId);

    @Query("""
            SELECT s FROM ExpenseSplit s
            JOIN FETCH s.member
            JOIN FETCH s.expense
            WHERE s.roomId = :roomId AND s.member.id = :memberId
            """)
    List<ExpenseSplit> findByRoomIdAndMemberIdWithExpenseAndMember(
            @Param("roomId") UUID roomId,
            @Param("memberId") UUID memberId
    );
}
