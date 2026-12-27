package com.roommanager.room.service;

import java.security.SecureRandom;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.entity.User;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.room.dto.AddMemberRequest;
import com.roommanager.room.dto.CreateRoomRequest;
import com.roommanager.room.dto.JoinRoomRequest;
import com.roommanager.room.dto.MemberResponse;
import com.roommanager.room.dto.RoomDetailResponse;
import com.roommanager.room.dto.RoomSummaryResponse;
import com.roommanager.room.dto.UpdateMemberRequest;
import com.roommanager.room.dto.UpdateRoomRequest;
import com.roommanager.room.entity.Member;
import com.roommanager.room.entity.Room;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.repository.RoomRepository;

@Service
public class RoomService {

    private static final long DEFAULT_MONTHLY_RENT_PAISE = 900_000L; // ₹9,000.00
    private static final short DEFAULT_RENT_DUE_DAY = 1;
    private static final String INVITE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int INVITE_CODE_LENGTH = 8;
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    private final RoomRepository roomRepository;
    private final MemberRepository memberRepository;
    private final UserRepository userRepository;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;

    public RoomService(
            RoomRepository roomRepository,
            MemberRepository memberRepository,
            UserRepository userRepository,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService
    ) {
        this.roomRepository = roomRepository;
        this.memberRepository = memberRepository;
        this.userRepository = userRepository;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
    }

    @Transactional
    public RoomDetailResponse createRoom(CreateRoomRequest request, AuthenticatedUser currentUser) {
        Room room = Room.builder()
                .name(request.name())
                .inviteCode(generateUniqueInviteCode())
                .monthlyRentPaise(request.monthlyRentPaise() != null ? request.monthlyRentPaise() : DEFAULT_MONTHLY_RENT_PAISE)
                .rentDueDay(request.rentDueDay() != null ? request.rentDueDay() : DEFAULT_RENT_DUE_DAY)
                .defaultParcelRatePaise(request.defaultParcelRatePaise())
                .currency("INR")
                .managerUserId(currentUser.id())
                .build();
        room = roomRepository.save(room);

        User user = userRepository.findById(currentUser.id()).orElse(null);
        String displayName = user != null ? user.getName() : currentUser.name();
        String phone = user != null ? user.getPhone() : null;

        Member managerMember = Member.builder()
                .room(room)
                .userId(currentUser.id())
                .name(displayName)
                .phone(phone)
                .role(MemberRole.MANAGER)
                .inCookingGroup(request.managerInCookingGroup() == null || request.managerInCookingGroup())
                .usesDailyParcel(Boolean.TRUE.equals(request.managerUsesDailyParcel()))
                .active(true)
                .build();
        managerMember = memberRepository.save(managerMember);

        auditLogService.record(
                room.getId(),
                currentUser.id(),
                "ROOM",
                room.getId(),
                "CREATED",
                "Created room \"" + room.getName() + "\" with monthly rent " + room.getMonthlyRentPaise() + " paise"
        );

        return toDetailResponse(room, managerMember, List.of(managerMember));
    }

    @Transactional(readOnly = true)
    public List<RoomSummaryResponse> listMyRooms(AuthenticatedUser currentUser) {
        return memberRepository.findActiveMembershipsWithRoom(currentUser.id()).stream()
                .map(m -> {
                    Room room = m.getRoom();
                    String visibleInviteCode = m.getRole() == MemberRole.MANAGER ? room.getInviteCode() : null;
                    return new RoomSummaryResponse(
                            room.getId(),
                            room.getName(),
                            room.getCurrency(),
                            room.getMonthlyRentPaise(),
                            room.getRentDueDay(),
                            room.getDefaultParcelRatePaise(),
                            m.getId(),
                            m.getRole(),
                            visibleInviteCode,
                            m.getJoinedAt()
                    );
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public RoomDetailResponse getRoomDetail(UUID roomId, AuthenticatedUser currentUser) {
        Member currentMember = roomAccessService.requireActiveMember(roomId, currentUser.id());
        Room room = currentMember.getRoom();
        List<Member> members = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        return toDetailResponse(room, currentMember, members);
    }

    @Transactional
    public RoomDetailResponse updateRoom(UUID roomId, UpdateRoomRequest request, AuthenticatedUser currentUser) {
        Member manager = roomAccessService.requireManager(roomId, currentUser.id());
        Room room = manager.getRoom();

        if (request.name() != null) {
            room.setName(request.name());
        }
        if (request.monthlyRentPaise() != null) {
            room.setMonthlyRentPaise(request.monthlyRentPaise());
        }
        if (request.rentDueDay() != null) {
            room.setRentDueDay(request.rentDueDay());
        }
        if (request.defaultParcelRatePaise() != null) {
            room.setDefaultParcelRatePaise(request.defaultParcelRatePaise());
        }
        if (Boolean.TRUE.equals(request.regenerateInviteCode())) {
            room.setInviteCode(generateUniqueInviteCode());
        }
        room = roomRepository.save(room);

        auditLogService.record(
                room.getId(),
                currentUser.id(),
                "ROOM",
                room.getId(),
                "UPDATED",
                "Updated room settings for \"" + room.getName() + "\""
        );

        List<Member> members = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        return toDetailResponse(room, manager, members);
    }

    @Transactional
    public MemberResponse addMember(UUID roomId, AddMemberRequest request, AuthenticatedUser currentUser) {
        Member manager = roomAccessService.requireManager(roomId, currentUser.id());
        Room room = manager.getRoom();

        Member member = Member.builder()
                .room(room)
                .userId(null)
                .name(request.name())
                .phone(StringUtils.hasText(request.phone()) ? request.phone() : null)
                .role(MemberRole.MEMBER)
                .inCookingGroup(request.inCookingGroup() == null || request.inCookingGroup())
                .usesDailyParcel(Boolean.TRUE.equals(request.usesDailyParcel()))
                .active(true)
                .build();
        member = memberRepository.save(member);

        auditLogService.record(
                room.getId(),
                currentUser.id(),
                "MEMBER",
                member.getId(),
                "CREATED",
                "Added member slot \"" + member.getName() + "\" (cooking=" + member.isInCookingGroup()
                        + ", parcel=" + member.isUsesDailyParcel() + ")"
        );

        return MemberResponse.from(member);
    }

    @Transactional
    public MemberResponse updateMember(
            UUID roomId,
            UUID memberId,
            UpdateMemberRequest request,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Member member = memberRepository.findByIdAndRoomId(memberId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Member not found in this room"));

        if (request.active() != null && !request.active() && member.getRole() == MemberRole.MANAGER) {
            throw new ApiException(HttpStatus.CONFLICT, "The room manager cannot be archived");
        }

        if (request.name() != null) {
            member.setName(request.name());
        }
        if (request.phone() != null) {
            member.setPhone(StringUtils.hasText(request.phone()) ? request.phone() : null);
        }
        if (request.inCookingGroup() != null) {
            member.setInCookingGroup(request.inCookingGroup());
        }
        if (request.usesDailyParcel() != null) {
            member.setUsesDailyParcel(request.usesDailyParcel());
        }
        if (request.active() != null) {
            member.setActive(request.active());
        }
        member = memberRepository.save(member);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "MEMBER",
                member.getId(),
                "UPDATED",
                "Updated member \"" + member.getName() + "\" (cooking=" + member.isInCookingGroup()
                        + ", parcel=" + member.isUsesDailyParcel() + ", active=" + member.isActive() + ")"
        );

        return MemberResponse.from(member);
    }

    @Transactional
    public RoomDetailResponse joinByInviteCode(JoinRoomRequest request, AuthenticatedUser currentUser) {
        Room room = roomRepository.findByInviteCode(request.inviteCode())
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Invalid invite code"));

        if (memberRepository.existsByRoomIdAndUserIdAndActiveTrue(room.getId(), currentUser.id())) {
            throw new ApiException(HttpStatus.CONFLICT, "You are already a member of this room");
        }

        Member joinedMember;
        if (request.claimMemberId() != null) {
            Member slot = memberRepository.findByIdAndRoomId(request.claimMemberId(), room.getId())
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Selected member slot not found in this room"));
            if (!slot.isActive()) {
                throw new ApiException(HttpStatus.CONFLICT, "Selected member slot is inactive");
            }
            if (slot.getUserId() != null) {
                throw new ApiException(HttpStatus.CONFLICT, "Selected member slot has already been claimed");
            }
            slot.setUserId(currentUser.id());
            joinedMember = memberRepository.save(slot);
        } else {
            User user = userRepository.findById(currentUser.id()).orElse(null);
            joinedMember = Member.builder()
                    .room(room)
                    .userId(currentUser.id())
                    .name(user != null ? user.getName() : currentUser.name())
                    .phone(user != null ? user.getPhone() : null)
                    .role(MemberRole.MEMBER)
                    .inCookingGroup(request.inCookingGroup() == null || request.inCookingGroup())
                    .usesDailyParcel(Boolean.TRUE.equals(request.usesDailyParcel()))
                    .active(true)
                    .build();
            joinedMember = memberRepository.save(joinedMember);
        }

        auditLogService.record(
                room.getId(),
                currentUser.id(),
                "MEMBER",
                joinedMember.getId(),
                "JOINED",
                "User \"" + currentUser.name() + "\" joined room as member \"" + joinedMember.getName() + "\""
        );

        List<Member> members = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(room.getId());
        return toDetailResponse(room, joinedMember, members);
    }

    private RoomDetailResponse toDetailResponse(Room room, Member currentMember, List<Member> activeMembers) {
        String visibleInviteCode = currentMember.getRole() == MemberRole.MANAGER ? room.getInviteCode() : null;
        return new RoomDetailResponse(
                room.getId(),
                room.getName(),
                room.getCurrency(),
                room.getMonthlyRentPaise(),
                room.getRentDueDay(),
                room.getDefaultParcelRatePaise(),
                room.getManagerUserId(),
                visibleInviteCode,
                currentMember.getId(),
                currentMember.getRole(),
                activeMembers.stream().map(MemberResponse::from).toList(),
                room.getCreatedAt()
        );
    }

    private String generateUniqueInviteCode() {
        for (int attempt = 0; attempt < 10; attempt++) {
            StringBuilder code = new StringBuilder(INVITE_CODE_LENGTH);
            for (int i = 0; i < INVITE_CODE_LENGTH; i++) {
                code.append(INVITE_ALPHABET.charAt(SECURE_RANDOM.nextInt(INVITE_ALPHABET.length())));
            }
            String candidate = code.toString();
            if (!roomRepository.existsByInviteCode(candidate)) {
                return candidate;
            }
        }
        throw new IllegalStateException("Unable to generate a unique invite code");
    }
}
