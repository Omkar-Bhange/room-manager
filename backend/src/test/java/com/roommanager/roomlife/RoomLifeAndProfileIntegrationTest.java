package com.roommanager.roomlife;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import com.roommanager.audit.repository.AuditLogRepository;
import com.roommanager.auth.repository.RefreshTokenRepository;
import com.roommanager.auth.repository.UserRepository;
import com.roommanager.board.repository.NoticeRepository;
import com.roommanager.board.repository.PollOptionRepository;
import com.roommanager.board.repository.PollRepository;
import com.roommanager.board.repository.PollVoteRepository;
import com.roommanager.duty.repository.DutyLogRepository;
import com.roommanager.duty.repository.DutyQueueRepository;
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.repository.RefundRepository;
import com.roommanager.notification.repository.DeviceTokenRepository;
import com.roommanager.notification.repository.NotificationRepository;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.repository.RoomRepository;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class RoomLifeAndProfileIntegrationTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private PollVoteRepository pollVoteRepository;
    @Autowired private PollOptionRepository pollOptionRepository;
    @Autowired private PollRepository pollRepository;
    @Autowired private NoticeRepository noticeRepository;
    @Autowired private DutyLogRepository dutyLogRepository;
    @Autowired private DutyQueueRepository dutyQueueRepository;
    @Autowired private DeviceTokenRepository deviceTokenRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private RefundRepository refundRepository;
    @Autowired private PaymentRepository paymentRepository;
    @Autowired private ExpenseSplitRepository expenseSplitRepository;
    @Autowired private ExpenseRepository expenseRepository;
    @Autowired private OpeningBalanceRepository openingBalanceRepository;
    @Autowired private AuditLogRepository auditLogRepository;
    @Autowired private MemberRepository memberRepository;
    @Autowired private RoomRepository roomRepository;
    @Autowired private RefreshTokenRepository refreshTokenRepository;
    @Autowired private UserRepository userRepository;

    @BeforeEach
    void cleanDb() {
        pollVoteRepository.deleteAll();
        pollOptionRepository.deleteAll();
        pollRepository.deleteAll();
        noticeRepository.deleteAll();
        dutyLogRepository.deleteAll();
        dutyQueueRepository.deleteAll();
        deviceTokenRepository.deleteAll();
        notificationRepository.deleteAll();
        refundRepository.deleteAll();
        paymentRepository.deleteAll();
        expenseSplitRepository.deleteAll();
        expenseRepository.deleteAll();
        openingBalanceRepository.deleteAll();
        auditLogRepository.deleteAll();
        memberRepository.deleteAll();
        roomRepository.deleteAll();
        refreshTokenRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    void profileDutiesNoticesPollsDeviceTokensAndMemberLedgerDetailWork() throws Exception {
        String omkarToken = registerAndGetToken("Omkar", "omkar.rl@example.com");
        String rahulToken = registerAndGetToken("Rahul", "rahul.rl@example.com");

        // Update profile with phone & avatar URL
        mockMvc.perform(patch("/api/v1/users/me")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Omkar Patil\",\"phone\":\"9876543210\",\"avatarUrl\":\"https://example.com/omkar.png\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Omkar Patil"))
                .andExpect(jsonPath("$.phone").value("9876543210"))
                .andExpect(jsonPath("$.avatarUrl").value("https://example.com/omkar.png"));

        // Register FCM device token
        mockMvc.perform(post("/api/v1/devices/register")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fcmToken\":\"fake-fcm-token-123\",\"platform\":\"ANDROID\"}"))
                .andExpect(status().isOk());

        // Create room & join Rahul
        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Room 101\",\"monthlyRentPaise\":600000,\"rentDueDay\":1}"))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode roomJson = objectMapper.readTree(roomRes.getResponse().getContentAsString());
        String roomId = roomJson.get("id").asString();
        String inviteCode = roomJson.get("inviteCode").asString();

        MvcResult joinRes = mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"inviteCode\":\"" + inviteCode + "\"}"))
                .andExpect(status().isOk())
                .andReturn();
        String rahulMemberId = objectMapper.readTree(joinRes.getResponse().getContentAsString())
                .get("myMemberId").asString();

        // Member Ledger Detail endpoint
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isCreated());

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/members/" + rahulMemberId + "/ledger-detail")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Rahul"))
                .andExpect(jsonPath("$.summary.rentChargesPaise").value(300000))
                .andExpect(jsonPath("$.entries.length()").value(1));

        // Water Daily Queue: auto-seeded [Omkar Patil, Rahul]
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/duties/WATER")
                        .header("Authorization", "Bearer " + omkarToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Omkar Patil"))
                .andExpect(jsonPath("$.queue.length()").value(2));

        // Mark Omkar done -> Rahul becomes current turn
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + omkarToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Rahul"))
                .andExpect(jsonPath("$.recentLogs.length()").value(1));

        // Fair absent skip: Rahul absent -> Omkar covers today, Rahul STAYS next!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/skip-absent")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Rahul"))
                .andExpect(jsonPath("$.recentLogs[0].status").value("SKIPPED_ABSENT"))
                .andExpect(jsonPath("$.recentLogs[0].actualMemberName").value("Omkar Patil"));

        // Garbage weekly Sunday board works with the same engine
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/duties/GARBAGE")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.scheduleLabel").value("Every Sunday"));

        // 24-Hour Notice Board
        MvcResult noticeRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/notices")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"message\":\"Gas cylinder almost empty!\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.message").value("Gas cylinder almost empty!"))
                .andReturn();
        String noticeId = objectMapper.readTree(noticeRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/notices")
                        .header("Authorization", "Bearer " + omkarToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1));

        mockMvc.perform(delete("/api/v1/rooms/" + roomId + "/notices/" + noticeId)
                        .header("Authorization", "Bearer " + omkarToken))
                .andExpect(status().isOk());

        // WhatsApp-style Poll: create, vote, change vote, close
        MvcResult pollRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/polls")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"question\":\"Cricket at 5 PM?\",\"options\":[\"Coming\",\"Not coming\"],\"allowMultiple\":false}"))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode pollJson = objectMapper.readTree(pollRes.getResponse().getContentAsString());
        String pollId = pollJson.get("id").asString();
        String optComing = pollJson.get("options").get(0).get("id").asString();
        String optNotComing = pollJson.get("options").get(1).get("id").asString();

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/polls/" + pollId + "/vote")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"optionIds\":[\"" + optComing + "\"]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.options[0].voteCount").value(1))
                .andExpect(jsonPath("$.options[0].voterNames[0]").value("Rahul"));

        // Change vote to Not coming
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/polls/" + pollId + "/vote")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"optionIds\":[\"" + optNotComing + "\"]}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.options[0].voteCount").value(0))
                .andExpect(jsonPath("$.options[1].voteCount").value(1));

        // Unregister FCM token on logout
        mockMvc.perform(delete("/api/v1/devices")
                        .header("Authorization", "Bearer " + omkarToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fcmToken\":\"fake-fcm-token-123\"}"))
                .andExpect(status().isOk());
    }

    private String registerAndGetToken(String name, String email) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"" + name + "\",\"email\":\"" + email + "\",\"password\":\"Password123\"}"))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("accessToken").asString();
    }
}
