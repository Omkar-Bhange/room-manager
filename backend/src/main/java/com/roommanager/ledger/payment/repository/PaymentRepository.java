package com.roommanager.ledger.payment.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.payment.entity.Payment;

public interface PaymentRepository extends JpaRepository<Payment, UUID> {

    @Query("SELECT p FROM Payment p JOIN FETCH p.member WHERE p.id = :id AND p.roomId = :roomId")
    Optional<Payment> findByIdAndRoomIdWithMember(@Param("id") UUID id, @Param("roomId") UUID roomId);

    @Query("""
            SELECT p FROM Payment p
            JOIN FETCH p.member
            WHERE p.roomId = :roomId
              AND (:memberId IS NULL OR p.member.id = :memberId)
              AND (:status IS NULL OR p.status = :status)
            ORDER BY p.paidAt DESC, p.createdAt DESC
            """)
    List<Payment> searchByRoom(
            @Param("roomId") UUID roomId,
            @Param("memberId") UUID memberId,
            @Param("status") TransferStatus status
    );

    @Query("SELECT p FROM Payment p JOIN FETCH p.member WHERE p.roomId = :roomId")
    List<Payment> findByRoomIdWithMember(@Param("roomId") UUID roomId);

    @Query("SELECT p FROM Payment p JOIN FETCH p.member WHERE p.roomId = :roomId AND p.member.id = :memberId")
    List<Payment> findByRoomIdAndMemberIdWithMember(@Param("roomId") UUID roomId, @Param("memberId") UUID memberId);
}
