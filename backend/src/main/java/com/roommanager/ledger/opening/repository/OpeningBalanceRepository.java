package com.roommanager.ledger.opening.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.opening.entity.OpeningBalance;

public interface OpeningBalanceRepository extends JpaRepository<OpeningBalance, UUID> {

    @Query("SELECT ob FROM OpeningBalance ob JOIN FETCH ob.member WHERE ob.roomId = :roomId ORDER BY ob.asOfDate ASC, ob.createdAt ASC")
    List<OpeningBalance> findByRoomIdWithMember(@Param("roomId") UUID roomId);

    @Query("SELECT ob FROM OpeningBalance ob JOIN FETCH ob.member WHERE ob.roomId = :roomId AND ob.member.id = :memberId ORDER BY ob.asOfDate ASC, ob.createdAt ASC")
    List<OpeningBalance> findByRoomIdAndMemberIdWithMember(@Param("roomId") UUID roomId, @Param("memberId") UUID memberId);

    @Query("SELECT ob FROM OpeningBalance ob JOIN FETCH ob.member WHERE ob.id = :id AND ob.roomId = :roomId")
    Optional<OpeningBalance> findByIdAndRoomIdWithMember(@Param("id") UUID id, @Param("roomId") UUID roomId);
}
