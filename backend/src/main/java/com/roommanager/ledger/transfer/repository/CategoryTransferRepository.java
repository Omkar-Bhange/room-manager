package com.roommanager.ledger.transfer.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.ledger.transfer.entity.CategoryTransfer;

public interface CategoryTransferRepository extends JpaRepository<CategoryTransfer, UUID> {

    @Query("SELECT t FROM CategoryTransfer t JOIN FETCH t.member WHERE t.id = :id AND t.roomId = :roomId")
    Optional<CategoryTransfer> findByIdAndRoomIdWithMember(@Param("id") UUID id, @Param("roomId") UUID roomId);

    @Query("SELECT t FROM CategoryTransfer t JOIN FETCH t.member WHERE t.roomId = :roomId ORDER BY t.transferDate DESC, t.createdAt DESC")
    List<CategoryTransfer> findByRoomIdWithMember(@Param("roomId") UUID roomId);

    @Query("SELECT t FROM CategoryTransfer t JOIN FETCH t.member WHERE t.roomId = :roomId AND t.member.id = :memberId ORDER BY t.transferDate DESC, t.createdAt DESC")
    List<CategoryTransfer> findByRoomIdAndMemberIdWithMember(
            @Param("roomId") UUID roomId,
            @Param("memberId") UUID memberId
    );
}
