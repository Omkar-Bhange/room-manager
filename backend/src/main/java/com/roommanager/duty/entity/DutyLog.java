package com.roommanager.duty.entity;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

import com.roommanager.room.entity.Member;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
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
@Table(name = "duty_logs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class DutyLog {

    @Id
    private UUID id;

    @Column(name = "room_id", nullable = false)
    private UUID roomId;

    @Column(name = "duty_type", nullable = false, length = 20)
    private String dutyType; // WATER | GARBAGE

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "scheduled_member_id", nullable = false)
    private Member scheduledMember;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "actual_member_id")
    private Member actualMember;

    @Column(name = "duty_date", nullable = false)
    private LocalDate dutyDate;

    @Column(nullable = false, length = 20)
    private String status; // DONE | SKIPPED_ABSENT

    @Column(length = 500)
    private String note;

    @Column(name = "marked_by", nullable = false)
    private UUID markedBy;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @PrePersist
    void onCreate() {
        if (this.id == null) this.id = UUID.randomUUID();
        if (this.createdAt == null) this.createdAt = Instant.now();
    }
}
