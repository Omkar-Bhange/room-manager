package com.roommanager.board.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.board.entity.Poll;

public interface PollRepository extends JpaRepository<Poll, UUID> {

    @Query("SELECT p FROM Poll p JOIN FETCH p.createdBy WHERE p.roomId = :roomId ORDER BY p.createdAt DESC")
    List<Poll> findByRoomIdWithCreator(@Param("roomId") UUID roomId);

    @Query("SELECT p FROM Poll p JOIN FETCH p.createdBy WHERE p.id = :id AND p.roomId = :roomId")
    Optional<Poll> findByIdAndRoomIdWithCreator(@Param("id") UUID id, @Param("roomId") UUID roomId);
}
