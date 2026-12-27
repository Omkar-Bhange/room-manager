package com.roommanager.duty.repository;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.duty.entity.DutyLog;

public interface DutyLogRepository extends JpaRepository<DutyLog, UUID> {

    @Query("""
            SELECT l FROM DutyLog l
            JOIN FETCH l.scheduledMember
            LEFT JOIN FETCH l.actualMember
            WHERE l.roomId = :roomId AND l.dutyType = :dutyType
            ORDER BY l.dutyDate DESC, l.createdAt DESC
            """)
    List<DutyLog> findRecent(@Param("roomId") UUID roomId, @Param("dutyType") String dutyType);
}
