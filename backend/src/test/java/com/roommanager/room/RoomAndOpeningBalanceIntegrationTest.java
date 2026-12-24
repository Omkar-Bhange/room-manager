package com.roommanager.room;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;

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
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.repository.RefundRepository;
import com.roommanager.notification.repository.NotificationRepository;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.repository.RoomRepository;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class RoomAndOpeningBalanceIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private AuditLogRepository auditLogRepository;

    @Autowired
    private ExpenseSplitRepository expenseSplitRepository;

    @Autowired
    private ExpenseRepository expenseRepository;

    @Autowired
    private NotificationRepository notificationRepository;

    @Autowired
    private RefundRepository refundRepository;

    @Autowired
    private PaymentRepository paymentRepository;

    @Autowired
    private OpeningBalanceRepository openingBalanceRepository;

    @Autowired
    private MemberRepository memberRepository;

    @Autowired
    private RoomRepository roomRepository;

    @Autowired
    private RefreshTokenRepository refreshTokenRepository;

    @Autowired
    private UserRepository userRepository;

    @BeforeEach
    void cleanDb() {
        notificationRepository.deleteAll();
        refundRepository.deleteAll();
        paymentRepository.deleteAll();
        expenseSplitRepository.deleteAll();
        expenseRepository.deleteAll();
        auditLogRepository.deleteAll();
        openingBalanceRepository.deleteAll();
        memberRepository.deleteAll();
        roomRepository.deleteAll();
        refreshTokenRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    void fullRoomSetupInviteJoinAndOpeningBalanceLockFlow() throws Exception {
        String managerToken = registerAndGetAccessToken("Omkar Manager", "omkar.room@example.com");
        String rahulToken = registerAndGetAccessToken("Rahul", "rahul.room@example.com");
        String amitToken = registerAndGetAccessToken("Amit", "amit.room@example.com");

        // Manager creates Room 302
        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "Room 302",
                                  "monthlyRentPaise": 900000,
                                  "rentDueDay": 5,
                                  "defaultParcelRatePaise": 9000
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Room 302"))
                .andExpect(jsonPath("$.myRole").value("MANAGER"))
                .andExpect(jsonPath("$.inviteCode").isNotEmpty())
                .andReturn();

        JsonNode roomJson = objectMapper.readTree(roomRes.getResponse().getContentAsString());
        String roomId = roomJson.get("id").asString();
        String inviteCode = roomJson.get("inviteCode").asString();

        // Manager pre-adds Rahul (cooking) and Member #6 (daily parcel only)
        MvcResult rahulSlotRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/members")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "Rahul",
                                  "inCookingGroup": true,
                                  "usesDailyParcel": false
                                }
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        String rahulMemberId = objectMapper.readTree(rahulSlotRes.getResponse().getContentAsString())
                .get("id").asString();

        MvcResult parcelSlotRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/members")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "Vikram (Parcel)",
                                  "inCookingGroup": false,
                                  "usesDailyParcel": true
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.inCookingGroup").value(false))
                .andExpect(jsonPath("$.usesDailyParcel").value(true))
                .andReturn();
        String parcelMemberId = objectMapper.readTree(parcelSlotRes.getResponse().getContentAsString())
                .get("id").asString();

        // Manager sets opening balance: Rahul owes +₹2,400; Vikram owes +₹650 parcel
        MvcResult rahulObRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "category": "GENERAL",
                                  "amountPaise": 240000,
                                  "asOfDate": "2026-12-23",
                                  "note": "Pending Nov cooking + Dec rent"
                                }
                                """.formatted(rahulMemberId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.amountPaise").value(240000))
                .andExpect(jsonPath("$.locked").value(false))
                .andReturn();
        String rahulObId = objectMapper.readTree(rahulObRes.getResponse().getContentAsString())
                .get("id").asString();

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "category": "PARCEL",
                                  "amountPaise": 65000,
                                  "asOfDate": "2026-12-23",
                                  "note": "Past daily parcels"
                                }
                                """.formatted(parcelMemberId)))
                .andExpect(status().isCreated());

        // Rahul joins using invite code and claims his pre-created slot
        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "inviteCode": "%s",
                                  "claimMemberId": "%s"
                                }
                                """.formatted(inviteCode.toLowerCase(), rahulMemberId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.myRole").value("MEMBER"))
                .andExpect(jsonPath("$.myMemberId").value(rahulMemberId))
                .andExpect(jsonPath("$.inviteCode").doesNotExist());

        // Amit joins as a new member without claiming a slot
        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + amitToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"inviteCode\":\"" + inviteCode + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.myRole").value("MEMBER"));

        // Non-manager cannot add members or set opening balances
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/members")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Hacker\"}"))
                .andExpect(status().isForbidden());

        // Amit cannot confirm Rahul's opening balance
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances/" + rahulObId + "/confirm")
                        .header("Authorization", "Bearer " + amitToken))
                .andExpect(status().isForbidden());

        // Rahul confirms his own opening balance -> locked = true
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances/" + rahulObId + "/confirm")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.confirmedByMember").value(true))
                .andExpect(jsonPath("$.locked").value(true));

        // Manager cannot silently edit a locked opening balance
        mockMvc.perform(patch("/api/v1/rooms/" + roomId + "/opening-balances/" + rahulObId)
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"amountPaise\":100000}"))
                .andExpect(status().isConflict());

        // All active room members can read opening balances for transparency
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/opening-balances")
                        .header("Authorization", "Bearer " + amitToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2));

        // Audit logs captured the full history
        assertThat(auditLogRepository.findByRoomIdOrderByCreatedAtDesc(UUID.fromString(roomId)))
                .hasSizeGreaterThanOrEqualTo(7);
    }

    private String registerAndGetAccessToken(String name, String email) throws Exception {
        MvcResult result = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "%s",
                                  "email": "%s",
                                  "password": "Password123"
                                }
                                """.formatted(name, email)))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(result.getResponse().getContentAsString())
                .get("accessToken").asString();
    }
}
