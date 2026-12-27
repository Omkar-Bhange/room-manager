package com.roommanager.duty.repository;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.duty.entity.DutyQueueEntry;

public interface DutyQueueRepository extends JpaRepository<DutyQueueEntry, UUID> {

    @Query("SELECT q FROM DutyQueueEntry q JOIN FETCH q.member WHERE q.roomId = :roomId AND q.dutyType = :dutyType ORDER BY q.position ASC")
    List<DutyQueueEntry> findQueue(@Param("roomId") UUID roomId, @Param("dutyType") String dutyType);
}
