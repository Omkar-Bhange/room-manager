package com.roommanager.ledger.refund.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.refund.entity.Refund;

public interface RefundRepository extends JpaRepository<Refund, UUID> {

    @Query("SELECT r FROM Refund r JOIN FETCH r.member WHERE r.id = :id AND r.roomId = :roomId")
    Optional<Refund> findByIdAndRoomIdWithMember(@Param("id") UUID id, @Param("roomId") UUID roomId);

    @Query("""
            SELECT r FROM Refund r
            JOIN FETCH r.member
            WHERE r.roomId = :roomId
              AND (:memberId IS NULL OR r.member.id = :memberId)
              AND (:status IS NULL OR r.status = :status)
            ORDER BY r.refundedAt DESC, r.createdAt DESC
            """)
    List<Refund> searchByRoom(
            @Param("roomId") UUID roomId,
            @Param("memberId") UUID memberId,
            @Param("status") TransferStatus status
    );

    @Query("SELECT r FROM Refund r JOIN FETCH r.member WHERE r.roomId = :roomId")
    List<Refund> findByRoomIdWithMember(@Param("roomId") UUID roomId);

    @Query("SELECT r FROM Refund r JOIN FETCH r.member WHERE r.roomId = :roomId AND r.member.id = :memberId")
    List<Refund> findByRoomIdAndMemberIdWithMember(@Param("roomId") UUID roomId, @Param("memberId") UUID memberId);
}
