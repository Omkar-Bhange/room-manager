package com.roommanager.room.controller;

import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.room.dto.AddMemberRequest;
import com.roommanager.room.dto.CreateRoomRequest;
import com.roommanager.room.dto.JoinRoomRequest;
import com.roommanager.room.dto.MemberResponse;
import com.roommanager.room.dto.RoomDetailResponse;
import com.roommanager.room.dto.RoomSummaryResponse;
import com.roommanager.room.dto.UpdateMemberRequest;
import com.roommanager.room.dto.UpdateRoomRequest;
import com.roommanager.room.service.RoomService;

import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/v1/rooms")
public class RoomController {

    private final RoomService roomService;

    public RoomController(RoomService roomService) {
        this.roomService = roomService;
    }

    @PostMapping
    public ResponseEntity<RoomDetailResponse> createRoom(
            @Valid @RequestBody CreateRoomRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(roomService.createRoom(request, currentUser));
    }

    @GetMapping
    public ResponseEntity<List<RoomSummaryResponse>> listMyRooms(
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(roomService.listMyRooms(currentUser));
    }

    @PostMapping("/join")
    public ResponseEntity<RoomDetailResponse> joinRoom(
            @Valid @RequestBody JoinRoomRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(roomService.joinByInviteCode(request, currentUser));
    }

    @GetMapping("/{roomId}")
    public ResponseEntity<RoomDetailResponse> getRoomDetail(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(roomService.getRoomDetail(roomId, currentUser));
    }

    @PatchMapping("/{roomId}")
    public ResponseEntity<RoomDetailResponse> updateRoom(
            @PathVariable UUID roomId,
            @Valid @RequestBody UpdateRoomRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(roomService.updateRoom(roomId, request, currentUser));
    }

    @PostMapping("/{roomId}/members")
    public ResponseEntity<MemberResponse> addMember(
            @PathVariable UUID roomId,
            @Valid @RequestBody AddMemberRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(roomService.addMember(roomId, request, currentUser));
    }

    @PatchMapping("/{roomId}/members/{memberId}")
    public ResponseEntity<MemberResponse> updateMember(
            @PathVariable UUID roomId,
            @PathVariable UUID memberId,
            @Valid @RequestBody UpdateMemberRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(roomService.updateMember(roomId, memberId, request, currentUser));
    }
}
