package com.roommanager.room.service;

import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;

@Service
public class RoomAccessService {

    private final MemberRepository memberRepository;

    public RoomAccessService(MemberRepository memberRepository) {
        this.memberRepository = memberRepository;
    }

    public Member requireActiveMember(UUID roomId, UUID userId) {
        return memberRepository.findByRoomIdAndUserIdAndActiveTrue(roomId, userId)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "You are not an active member of this room"));
    }

    public Member requireManager(UUID roomId, UUID userId) {
        Member member = requireActiveMember(roomId, userId);
        if (member.getRole() != MemberRole.MANAGER) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Only the room manager can perform this action");
        }
        return member;
    }
}
