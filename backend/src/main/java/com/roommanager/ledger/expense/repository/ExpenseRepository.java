package com.roommanager.ledger.expense.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.PeriodType;

public interface ExpenseRepository extends JpaRepository<Expense, UUID> {

    Optional<Expense> findByIdAndRoomId(UUID id, UUID roomId);

    boolean existsByRoomIdAndCategoryAndPeriodTypeAndPeriodLabelAndStatus(
            UUID roomId,
            ExpenseCategory category,
            PeriodType periodType,
            String periodLabel,
            ExpenseStatus status
    );

    @Query("""
            SELECT e FROM Expense e
            WHERE e.roomId = :roomId
              AND (:category IS NULL OR e.category = :category)
              AND (:status IS NULL OR e.status = :status)
              AND (:periodLabel IS NULL OR e.periodLabel = :periodLabel)
            ORDER BY e.expenseDate DESC, e.createdAt DESC
            """)
    List<Expense> searchByRoom(
            @Param("roomId") UUID roomId,
            @Param("category") ExpenseCategory category,
            @Param("status") ExpenseStatus status,
            @Param("periodLabel") String periodLabel
    );
}
