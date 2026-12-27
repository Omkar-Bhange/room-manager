package com.roommanager.board.repository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;

import com.roommanager.board.entity.PollOption;

public interface PollOptionRepository extends JpaRepository<PollOption, UUID> {

    List<PollOption> findByPollIdInOrderByPositionAsc(Collection<UUID> pollIds);

    List<PollOption> findByPollIdOrderByPositionAsc(UUID pollId);
}
