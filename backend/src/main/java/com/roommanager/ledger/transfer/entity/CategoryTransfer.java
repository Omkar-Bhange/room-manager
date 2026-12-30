package com.roommanager.ledger.transfer.entity;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.room.entity.Member;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "category_transfers")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CategoryTransfer {

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "member_id", nullable = false)
    private Member member;

    @Enumerated(EnumType.STRING)
    @Column(name = "from_bucket", nullable = false, length = 20)
    private AccountBucket fromBucket;

    @Enumerated(EnumType.STRING)
    @Column(name = "to_bucket", nullable = false, length = 20)
    private AccountBucket toBucket;

    @Column(name = "amount_paise", nullable = false)
    private long amountPaise;

    @Column(name = "from_month", length = 7)
    private String fromMonth;

    @Column(name = "to_month", length = 7)
    private String toMonth;

    @Column(name = "transfer_date", nullable = false)
    private LocalDate transferDate;

    @Column(nullable = false, length = 500)
    private String note;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ExpenseStatus status; // ACTIVE | VOIDED

    @Column(name = "void_reason", length = 500)
    private String voidReason;

    @Column(name = "voided_at")
    private Instant voidedAt;

    @Column(name = "voided_by")
    private UUID voidedBy;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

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
        if (this.transferDate == null) {
            this.transferDate = LocalDate.now();
        }
        if (this.createdAt == null) {
            this.createdAt = Instant.now();
        }
    }
}
