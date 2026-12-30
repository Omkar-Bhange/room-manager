package com.roommanager.ledger.refund.entity;

import java.time.Instant;
import java.util.UUID;

import com.roommanager.ledger.model.AccountBucket;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.PaymentMethod;
import com.roommanager.ledger.model.RefundType;
import com.roommanager.ledger.model.TransferStatus;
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
@Table(name = "refunds")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Refund {

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "member_id", nullable = false)
    private Member member;

    @Column(name = "amount_paise", nullable = false)
    private long amountPaise;

    @Enumerated(EnumType.STRING)
    @Column(name = "refund_type", nullable = false, length = 30)
    private RefundType refundType;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private AccountBucket bucket;

    @Column(name = "billing_month", length = 7)
    private String billingMonth;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private PaymentMethod method;

    @Column(name = "transaction_ref", length = 120)
    private String transactionRef;

    @Column(name = "proof_url")
    private String proofUrl;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private TransferStatus status;

    @Column(nullable = false, length = 500)
    private String reason;

    @Column(name = "rejection_reason", length = 500)
    private String rejectionReason;

    @Column(name = "void_reason", length = 500)
    private String voidReason;

    @Column(name = "refunded_at", nullable = false)
    private Instant refundedAt;

    @Column(name = "requested_by", nullable = false)
    private UUID requestedBy;

    @Column(name = "verified_at")
    private Instant verifiedAt;

    @Column(name = "verified_by")
    private UUID verifiedBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        if (this.id == null) {
            this.id = UUID.randomUUID();
        }
        if (this.refundType == null) {
            this.refundType = RefundType.ADVANCE_WITHDRAWAL;
        }
        if (this.bucket == null) {
            this.bucket = AccountBucket.GENERAL;
        }
        if (this.status == null) {
            this.status = TransferStatus.PENDING;
        }
        if (this.refundedAt == null) {
            this.refundedAt = now;
        }
        if (this.billingMonth == null || this.billingMonth.isBlank()) {
            this.billingMonth = BillingMonthUtil.fromInstant(this.refundedAt);
        }
        if (this.createdAt == null) {
            this.createdAt = now;
        }
    }
}
