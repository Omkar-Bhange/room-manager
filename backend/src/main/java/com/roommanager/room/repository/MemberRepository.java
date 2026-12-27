package com.roommanager.room.repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.room.entity.Member;

public interface MemberRepository extends JpaRepository<Member, UUID> {

    Optional<Member> findByRoomIdAndUserIdAndActiveTrue(UUID roomId, UUID userId);

    Optional<Member> findByIdAndRoomId(UUID id, UUID roomId);

    List<Member> findByRoomIdAndActiveTrueOrderByJoinedAtAsc(UUID roomId);

    List<Member> findByRoomIdOrderByJoinedAtAsc(UUID roomId);

    @Query("SELECT m FROM Member m JOIN FETCH m.room WHERE m.userId = :userId AND m.active = TRUE ORDER BY m.joinedAt DESC")
    List<Member> findActiveMembershipsWithRoom(@Param("userId") UUID userId);

    List<Member> findByUserIdAndActiveTrue(UUID userId);

    boolean existsByRoomIdAndUserIdAndActiveTrue(UUID roomId, UUID userId);
}
