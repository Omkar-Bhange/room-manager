package com.roommanager.ledger;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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
class SpendingSummaryIntegrationTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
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
    void weeklyCookingAndOutOfPocketRoommateCreditWorkLikeRealNotes() throws Exception {
        String managerToken = registerAndGetToken("Omkar", "omkar.wk@example.com");
        String tusharToken = registerAndGetToken("Tushar", "tushar.wk@example.com");

        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Room 101\",\"monthlyRentPaise\":900000,\"rentDueDay\":1}"))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode roomJson = objectMapper.readTree(roomRes.getResponse().getContentAsString());
        String roomId = roomJson.get("id").asString();
        String inviteCode = roomJson.get("inviteCode").asString();
        String omkarId = roomJson.get("myMemberId").asString();

        String tusharId = addMember(roomId, managerToken, "Tushar", true, false);
        String arjunId = addMember(roomId, managerToken, "Arjun", true, false);

        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + tusharToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"inviteCode\":\"" + inviteCode + "\",\"claimMemberId\":\"" + tusharId + "\"}"))
                .andExpect(status().isOk());

        // Monthly rent: ₹9,000 across 3 = ₹3,000 each
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isCreated());

        // Week 2026-W50 (7-13 Dec): Omkar buys veggies ₹150 (3 members = ₹50 each)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "category": "COOKING",
                                  "periodType": "WEEKLY",
                                  "periodLabel": "2026-W50",
                                  "title": "Vegetables (potato, tomato)",
                                  "totalAmountPaise": 15000,
                                  "splitMode": "EQUAL_SELECTED",
                                  "selectedMemberIds": ["%s","%s","%s"],
                                  "expenseDate": "2026-12-08"
                                }
                                """.formatted(omkarId, tusharId, arjunId)))
                .andExpect(status().isCreated());

        // Week 2026-W51 (14-20 Dec): Tushar buys ₹150 vegetables out of pocket (split 3 ways = ₹50 each)
        // Tushar gets auto-credited ₹150 verified payment!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "category": "COOKING",
                                  "periodType": "WEEKLY",
                                  "periodLabel": "2026-W51",
                                  "title": "Tushar vegetables",
                                  "totalAmountPaise": 15000,
                                  "splitMode": "EQUAL_SELECTED",
                                  "selectedMemberIds": ["%s","%s","%s"],
                                  "expenseDate": "2026-12-19",
                                  "paidByMemberId": "%s"
                                }
                                """.formatted(omkarId, tusharId, arjunId, tusharId)))
                .andExpect(status().isCreated());

        // Verify Tushar's live balance: Rent 3000 + Cook 50 + Cook 50 - Out-of-pocket credit 150 = 2950
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + tusharToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.rentChargesPaise").value(300000))
                .andExpect(jsonPath("$.summary.cookingChargesPaise").value(10000))
                .andExpect(jsonPath("$.summary.verifiedPaymentsPaise").value(15000))
                .andExpect(jsonPath("$.summary.netBalancePaise").value(295000));

        // Verify spending summary cleanly separates Rent & Bills vs Weekly Cooking
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/spending/summary?month=2026-12")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.monthBreakdown.rentTotalPaise").value(900000))
                .andExpect(jsonPath("$.monthBreakdown.rentAndBillsSubtotalPaise").value(900000))
                .andExpect(jsonPath("$.monthBreakdown.cookingTotalPaise").value(30000))
                .andExpect(jsonPath("$.monthBreakdown.totalSpentPaise").value(930000))
                .andExpect(jsonPath("$.weeklyCooking.length()").value(2))
                .andExpect(jsonPath("$.weeklyCooking[0].weekLabel").value("2026-W51"))
                .andExpect(jsonPath("$.weeklyCooking[0].totalPaise").value(15000))
                .andExpect(jsonPath("$.weeklyCooking[1].weekLabel").value("2026-W50"))
                .andExpect(jsonPath("$.weeklyCooking[1].totalPaise").value(15000));
    }

    private String addMember(String roomId, String token, String name, boolean cooking, boolean parcel) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/members")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"" + name + "\",\"inCookingGroup\":" + cooking + ",\"usesDailyParcel\":" + parcel + "}"))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("id").asString();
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
