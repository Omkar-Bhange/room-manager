package com.roommanager.ledger.expense.entity;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.PeriodType;
import com.roommanager.ledger.model.SplitMode;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "expenses")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Expense {

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ExpenseCategory category;

    @Enumerated(EnumType.STRING)
    @Column(name = "period_type", nullable = false, length = 20)
    private PeriodType periodType;

    @Column(name = "period_label", nullable = false, length = 32)
    private String periodLabel;

    @Column(nullable = false, length = 200)
    private String title;

    @Column(name = "total_amount_paise", nullable = false)
    private long totalAmountPaise;

    @Enumerated(EnumType.STRING)
    @Column(name = "split_mode", nullable = false, length = 20)
    private SplitMode splitMode;

    @Column(name = "proof_url")
    private String proofUrl;

    @Column(length = 500)
    private String note;

    @Column(name = "expense_date", nullable = false)
    private LocalDate expenseDate;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ExpenseStatus status;

    @Column(name = "void_reason", length = 500)
    private String voidReason;

    @Column(name = "voided_at")
    private Instant voidedAt;

    @Column(name = "voided_by")
    private UUID voidedBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @PrePersist
    void onCreate() {
        if (this.id == null) {
            this.id = UUID.randomUUID();
        }
        if (this.status == null) {
            this.status = ExpenseStatus.ACTIVE;
        }
        if (this.createdAt == null) {
            this.createdAt = Instant.now();
        }
    }
}
