package com.roommanager.board.controller;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.board.dto.NoticeResponse;
import com.roommanager.board.dto.NoticeResponse.PollResponse;
import com.roommanager.board.service.RoomBoardService;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

@RestController
@RequestMapping("/api/v1/rooms/{roomId}")
public class RoomBoardController {

    private final RoomBoardService boardService;

    public RoomBoardController(RoomBoardService boardService) {
        this.boardService = boardService;
    }

    @GetMapping("/notices")
    public ResponseEntity<List<NoticeResponse>> listNotices(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(boardService.listActiveNotices(roomId, currentUser));
    }

    @PostMapping("/notices")
    public ResponseEntity<NoticeResponse> postNotice(
            @PathVariable UUID roomId,
            @Valid @RequestBody PostNoticeRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(boardService.postNotice(roomId, request.message(), currentUser));
    }

    @DeleteMapping("/notices/{noticeId}")
    public ResponseEntity<Map<String, String>> deleteNotice(
            @PathVariable UUID roomId,
            @PathVariable UUID noticeId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        boardService.deleteNotice(roomId, noticeId, currentUser);
        return ResponseEntity.ok(Map.of("message", "Notice removed"));
    }

    @GetMapping("/polls")
    public ResponseEntity<List<PollResponse>> listPolls(
            @PathVariable UUID roomId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(boardService.listPolls(roomId, currentUser));
    }

    @PostMapping("/polls")
    public ResponseEntity<PollResponse> createPoll(
            @PathVariable UUID roomId,
            @Valid @RequestBody CreatePollRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.status(HttpStatus.CREATED).body(boardService.createPoll(
                roomId,
                request.question(),
                request.options(),
                Boolean.TRUE.equals(request.allowMultiple()),
                currentUser
        ));
    }

    @PostMapping("/polls/{pollId}/vote")
    public ResponseEntity<PollResponse> vote(
            @PathVariable UUID roomId,
            @PathVariable UUID pollId,
            @RequestBody VoteRequest request,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(boardService.castVote(roomId, pollId, request.optionIds(), currentUser));
    }

    @PostMapping("/polls/{pollId}/close")
    public ResponseEntity<PollResponse> closePoll(
            @PathVariable UUID roomId,
            @PathVariable UUID pollId,
            @AuthenticationPrincipal AuthenticatedUser currentUser
    ) {
        return ResponseEntity.ok(boardService.closePoll(roomId, pollId, currentUser));
    }

    public record PostNoticeRequest(
            @NotBlank(message = "Notice message is required")
            @Size(max = 1000, message = "Notice must be at most 1000 characters")
            String message
    ) {
    }

    public record CreatePollRequest(
            @NotBlank(message = "Poll question is required")
            @Size(max = 300, message = "Question must be at most 300 characters")
            String question,
            List<String> options,
            Boolean allowMultiple
    ) {
    }

    public record VoteRequest(List<UUID> optionIds) {
    }
}
