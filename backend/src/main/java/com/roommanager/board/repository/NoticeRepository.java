package com.roommanager.board.repository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.board.entity.Notice;

public interface NoticeRepository extends JpaRepository<Notice, UUID> {

    @Query("SELECT n FROM Notice n JOIN FETCH n.author WHERE n.roomId = :roomId AND n.expiresAt > :now ORDER BY n.createdAt DESC")
    List<Notice> findActiveNotices(@Param("roomId") UUID roomId, @Param("now") Instant now);

    @Query("SELECT n FROM Notice n JOIN FETCH n.author WHERE n.id = :id AND n.roomId = :roomId")
    Optional<Notice> findByIdAndRoomIdWithAuthor(@Param("id") UUID id, @Param("roomId") UUID roomId);
}
