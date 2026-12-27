package com.roommanager.board.service;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.board.dto.NoticeResponse;
import com.roommanager.board.dto.NoticeResponse.PollOptionDto;
import com.roommanager.board.dto.NoticeResponse.PollResponse;
import com.roommanager.board.entity.Notice;
import com.roommanager.board.entity.Poll;
import com.roommanager.board.entity.PollOption;
import com.roommanager.board.entity.PollVote;
import com.roommanager.board.repository.NoticeRepository;
import com.roommanager.board.repository.PollOptionRepository;
import com.roommanager.board.repository.PollRepository;
import com.roommanager.board.repository.PollVoteRepository;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class RoomBoardService {

    private static final Duration NOTICE_TTL = Duration.ofHours(24);

    private final NoticeRepository noticeRepository;
    private final PollRepository pollRepository;
    private final PollOptionRepository pollOptionRepository;
    private final PollVoteRepository pollVoteRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final NotificationService notificationService;

    public RoomBoardService(
            NoticeRepository noticeRepository,
            PollRepository pollRepository,
            PollOptionRepository pollOptionRepository,
            PollVoteRepository pollVoteRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            NotificationService notificationService
    ) {
        this.noticeRepository = noticeRepository;
        this.pollRepository = pollRepository;
        this.pollOptionRepository = pollOptionRepository;
        this.pollVoteRepository = pollVoteRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.notificationService = notificationService;
    }

    // ── 24-Hour Notice Board ─────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<NoticeResponse> listActiveNotices(UUID roomId, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        boolean isManager = actor.getRole() == MemberRole.MANAGER;
        return noticeRepository.findActiveNotices(roomId, Instant.now()).stream()
                .map(n -> new NoticeResponse(
                        n.getId(),
                        n.getAuthor().getId(),
                        n.getAuthor().getName(),
                        n.getMessage(),
                        n.getCreatedAt(),
                        n.getExpiresAt(),
                        isManager || n.getAuthor().getId().equals(actor.getId())
                ))
                .toList();
    }

    @Transactional
    public NoticeResponse postNotice(UUID roomId, String message, AuthenticatedUser currentUser) {
        Member author = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Instant now = Instant.now();
        Notice notice = noticeRepository.save(Notice.builder()
                .roomId(roomId)
                .author(author)
                .message(message.trim())
                .createdAt(now)
                .expiresAt(now.plus(NOTICE_TTL))
                .build());

        notifyOtherMembers(roomId, currentUser.id(), "NOTICE_POSTED",
                "Notice from " + author.getName(), notice.getMessage(), notice.getId());

        return new NoticeResponse(
                notice.getId(),
                author.getId(),
                author.getName(),
                notice.getMessage(),
                notice.getCreatedAt(),
                notice.getExpiresAt(),
                true
        );
    }

    @Transactional
    public void deleteNotice(UUID roomId, UUID noticeId, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Notice notice = noticeRepository.findByIdAndRoomIdWithAuthor(noticeId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Notice not found"));
        if (actor.getRole() != MemberRole.MANAGER && !notice.getAuthor().getId().equals(actor.getId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Only the author or manager can remove this notice");
        }
        noticeRepository.delete(notice);
    }

    // ── WhatsApp-Style Polls ─────────────────────────────────────────────────

    @Transactional(readOnly = true)
    public List<PollResponse> listPolls(UUID roomId, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        List<Poll> polls = pollRepository.findByRoomIdWithCreator(roomId);
        if (polls.isEmpty()) {
            return List.of();
        }
        List<UUID> pollIds = polls.stream().map(Poll::getId).toList();
        Map<UUID, List<PollOption>> optionsByPoll = new HashMap<>();
        for (PollOption opt : pollOptionRepository.findByPollIdInOrderByPositionAsc(pollIds)) {
            optionsByPoll.computeIfAbsent(opt.getPoll().getId(), ignored -> new ArrayList<>()).add(opt);
        }
        Map<UUID, List<PollVote>> votesByPoll = new HashMap<>();
        for (PollVote vote : pollVoteRepository.findByPollIdInWithMember(pollIds)) {
            votesByPoll.computeIfAbsent(vote.getPollId(), ignored -> new ArrayList<>()).add(vote);
        }
        return polls.stream()
                .map(p -> toPollResponse(
                        p,
                        optionsByPoll.getOrDefault(p.getId(), List.of()),
                        votesByPoll.getOrDefault(p.getId(), List.of()),
                        actor.getId()
                ))
                .toList();
    }

    @Transactional
    public PollResponse createPoll(
            UUID roomId,
            String question,
            List<String> optionTexts,
            boolean allowMultiple,
            AuthenticatedUser currentUser
    ) {
        Member creator = roomAccessService.requireActiveMember(roomId, currentUser.id());
        List<String> cleaned = optionTexts == null ? List.of() : optionTexts.stream()
                .filter(s -> s != null && !s.isBlank())
                .map(String::trim)
                .toList();
        if (cleaned.size() < 2 || cleaned.size() > 10) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "A poll must have between 2 and 10 options");
        }

        Poll poll = pollRepository.save(Poll.builder()
                .roomId(roomId)
                .createdBy(creator)
                .question(question.trim())
                .allowMultiple(allowMultiple)
                .closed(false)
                .build());

        List<PollOption> options = new ArrayList<>(cleaned.size());
        for (int i = 0; i < cleaned.size(); i++) {
            options.add(PollOption.builder()
                    .poll(poll)
                    .optionText(cleaned.get(i))
                    .position(i)
                    .build());
        }
        options = pollOptionRepository.saveAll(options);

        notifyOtherMembers(roomId, currentUser.id(), "POLL_CREATED",
                "New poll from " + creator.getName(), poll.getQuestion(), poll.getId());

        return toPollResponse(poll, options, List.of(), creator.getId());
    }

    @Transactional
    public PollResponse castVote(UUID roomId, UUID pollId, List<UUID> optionIds, AuthenticatedUser currentUser) {
        Member voter = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Poll poll = pollRepository.findByIdAndRoomIdWithCreator(pollId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Poll not found"));
        if (poll.isClosed() || (poll.getExpiresAt() != null && !poll.getExpiresAt().isAfter(Instant.now()))) {
            throw new ApiException(HttpStatus.CONFLICT, "This poll is closed");
        }

        List<PollOption> options = pollOptionRepository.findByPollIdOrderByPositionAsc(pollId);
        Set<UUID> validIds = new HashSet<>();
        for (PollOption o : options) validIds.add(o.getId());

        List<UUID> uniqueSelection = optionIds == null ? List.of() : optionIds.stream().distinct().toList();
        if (!poll.isAllowMultiple() && uniqueSelection.size() > 1) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "This poll only allows selecting one option");
        }
        for (UUID optId : uniqueSelection) {
            if (!validIds.contains(optId)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid poll option selected");
            }
        }

        // Replace voter's previous selection cleanly (lets members change or clear their vote!)
        pollVoteRepository.deleteByPollIdAndMemberId(pollId, voter.getId());
        if (!uniqueSelection.isEmpty()) {
            List<PollVote> newVotes = uniqueSelection.stream()
                    .map(optId -> PollVote.builder()
                            .pollId(pollId)
                            .optionId(optId)
                            .member(voter)
                            .build())
                    .toList();
            pollVoteRepository.saveAll(newVotes);
        }

        List<PollVote> allVotes = pollVoteRepository.findByPollIdInWithMember(List.of(pollId));
        return toPollResponse(poll, options, allVotes, voter.getId());
    }

    @Transactional
    public PollResponse closePoll(UUID roomId, UUID pollId, AuthenticatedUser currentUser) {
        Member actor = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Poll poll = pollRepository.findByIdAndRoomIdWithCreator(pollId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Poll not found"));
        if (actor.getRole() != MemberRole.MANAGER && !poll.getCreatedBy().getId().equals(actor.getId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Only the poll creator or manager can close this poll");
        }
        poll.setClosed(true);
        poll = pollRepository.save(poll);
        List<PollOption> options = pollOptionRepository.findByPollIdOrderByPositionAsc(pollId);
        List<PollVote> votes = pollVoteRepository.findByPollIdInWithMember(List.of(pollId));
        return toPollResponse(poll, options, votes, actor.getId());
    }

    private PollResponse toPollResponse(Poll poll, List<PollOption> options, List<PollVote> votes, UUID myMemberId) {
        Map<UUID, List<String>> votersByOption = new HashMap<>();
        List<UUID> myVoted = new ArrayList<>();
        Set<UUID> uniqueVoters = new HashSet<>();
        for (PollVote v : votes) {
            votersByOption.computeIfAbsent(v.getOptionId(), ignored -> new ArrayList<>()).add(v.getMember().getName());
            uniqueVoters.add(v.getMember().getId());
            if (v.getMember().getId().equals(myMemberId)) {
                myVoted.add(v.getOptionId());
            }
        }
        List<PollOptionDto> optDtos = options.stream()
                .map(o -> {
                    List<String> names = votersByOption.getOrDefault(o.getId(), List.of());
                    return new PollOptionDto(o.getId(), o.getOptionText(), names.size(), names);
                })
                .toList();

        return new PollResponse(
                poll.getId(),
                poll.getCreatedBy().getId(),
                poll.getCreatedBy().getName(),
                poll.getQuestion(),
                poll.isAllowMultiple(),
                poll.isClosed(),
                poll.getExpiresAt(),
                poll.getCreatedAt(),
                uniqueVoters.size(),
                myVoted,
                optDtos
        );
    }

    private void notifyOtherMembers(UUID roomId, UUID actorUserId, String type, String title, String body, UUID refId) {
        for (Member m : memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId)) {
            if (m.getUserId() != null && !m.getUserId().equals(actorUserId)) {
                notificationService.notifyUser(roomId, m.getUserId(), type, title, body, refId);
            }
        }
    }
}
