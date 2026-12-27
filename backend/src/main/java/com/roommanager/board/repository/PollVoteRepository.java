package com.roommanager.board.repository;

import java.util.Collection;
import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.roommanager.board.entity.PollVote;

public interface PollVoteRepository extends JpaRepository<PollVote, UUID> {

    @Query("SELECT v FROM PollVote v JOIN FETCH v.member WHERE v.pollId IN :pollIds")
    List<PollVote> findByPollIdInWithMember(@Param("pollIds") Collection<UUID> pollIds);

    @Modifying
    @Query("DELETE FROM PollVote v WHERE v.pollId = :pollId AND v.member.id = :memberId")
    void deleteByPollIdAndMemberId(@Param("pollId") UUID pollId, @Param("memberId") UUID memberId);
}
