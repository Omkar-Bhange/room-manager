package com.roommanager.ledger.opening.entity;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.OpeningBalanceCategory;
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
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "opening_balances")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class OpeningBalance {

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "member_id", nullable = false)
    private Member member;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private OpeningBalanceCategory category;

    /** Signed integer paise: positive (+) = member owes manager; negative (-) = advance credit. */
    @Column(name = "amount_paise", nullable = false)
    private long amountPaise;

    @Column(name = "as_of_date", nullable = false)
    private LocalDate asOfDate;

    @Column(name = "billing_month", length = 7)
    private String billingMonth;

    @Column(nullable = false, length = 500)
    private String note;

    @Column(name = "proof_url")
    private String proofUrl;

    @Column(name = "is_locked", nullable = false)
    private boolean locked;

    @Column(name = "confirmed_by_member", nullable = false)
    private boolean confirmedByMember;

    @Column(name = "confirmed_at")
    private Instant confirmedAt;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        if (this.id == null) {
            this.id = UUID.randomUUID();
        }
        if (this.createdAt == null) {
            this.createdAt = now;
        }
        if (this.billingMonth == null || this.billingMonth.isBlank()) {
            this.billingMonth = BillingMonthUtil.fromDate(this.asOfDate);
        }
        this.updatedAt = now;
    }

    @PreUpdate
    void onUpdate() {
        this.updatedAt = Instant.now();
    }
}
