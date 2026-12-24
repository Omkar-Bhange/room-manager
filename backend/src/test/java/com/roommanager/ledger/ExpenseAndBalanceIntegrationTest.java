package com.roommanager.ledger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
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
class ExpenseAndBalanceIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private NotificationRepository notificationRepository;

    @Autowired
    private RefundRepository refundRepository;

    @Autowired
    private PaymentRepository paymentRepository;

    @Autowired
    private ExpenseSplitRepository expenseSplitRepository;

    @Autowired
    private ExpenseRepository expenseRepository;

    @Autowired
    private OpeningBalanceRepository openingBalanceRepository;

    @Autowired
    private AuditLogRepository auditLogRepository;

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
        openingBalanceRepository.deleteAll();
        auditLogRepository.deleteAll();
        memberRepository.deleteAll();
        roomRepository.deleteAll();
        refreshTokenRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    void rentElectricityCookingParcelVoidAndLiveBalancesWorkEndToEnd() throws Exception {
        String managerToken = registerAndGetToken("Omkar", "omkar.exp@example.com");
        String rahulToken = registerAndGetToken("Rahul", "rahul.exp@example.com");

        // Create room (₹9,000 monthly rent, default parcel ₹90)
        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "name": "Room 302",
                                  "monthlyRentPaise": 900000,
                                  "rentDueDay": 1,
                                  "defaultParcelRatePaise": 9000
                                }
                                """))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode roomJson = objectMapper.readTree(roomRes.getResponse().getContentAsString());
        String roomId = roomJson.get("id").asString();
        String inviteCode = roomJson.get("inviteCode").asString();
        String managerMemberId = roomJson.get("myMemberId").asString();

        // Add 4 more cooking roommates + 1 parcel-only member (total 6 members)
        List<String> cookingIds = new ArrayList<>();
        cookingIds.add(managerMemberId);
        String rahulMemberId = addMember(roomId, managerToken, "Rahul", true, false);
        cookingIds.add(rahulMemberId);
        cookingIds.add(addMember(roomId, managerToken, "Amit", true, false));
        cookingIds.add(addMember(roomId, managerToken, "Sagar", true, false));
        cookingIds.add(addMember(roomId, managerToken, "Rohan", true, false));
        String parcelMemberId = addMember(roomId, managerToken, "Vikram", false, true);

        // Rahul joins room
        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"inviteCode":"%s","claimMemberId":"%s"}
                                """.formatted(inviteCode, rahulMemberId)))
                .andExpect(status().isOk());

        // Set Rahul opening balance: -₹1,500 advance (will offset his ₹1,500 rent to ₹0!)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "category": "RENT",
                                  "amountPaise": -150000,
                                  "asOfDate": "2026-11-30",
                                  "note": "Dec rent paid in advance"
                                }
                                """.formatted(rahulMemberId)))
                .andExpect(status().isCreated());

        // 1. Generate Monthly Rent (₹9,000 / 6 = ₹1,500 each)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.totalAmountPaise").value(900000))
                .andExpect(jsonPath("$.splits.length()").value(6))
                .andExpect(jsonPath("$.splits[0].shareAmountPaise").value(150000));

        // Duplicate monthly rent for 2026-12 blocked with 409 Conflict
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isConflict());

        // 2. Cooking weekly expense split across 4 of 5 (Rohan away this week)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "category": "COOKING",
                                  "periodType": "WEEKLY",
                                  "periodLabel": "2026-W52",
                                  "title": "Weekly Vegetables",
                                  "totalAmountPaise": 200000,
                                  "splitMode": "EQUAL_SELECTED",
                                  "selectedMemberIds": ["%s","%s","%s","%s"],
                                  "expenseDate": "2026-12-24",
                                  "note": "Rohan away this week"
                                }
                                """.formatted(cookingIds.get(0), cookingIds.get(1), cookingIds.get(2), cookingIds.get(3))))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.splits.length()").value(4))
                .andExpect(jsonPath("$.splits[0].shareAmountPaise").value(50000));

        // 3. Daily parcel quick-add (uses room default ₹90 & auto-targets Vikram!)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/daily-parcel")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"Lunch Parcel\",\"expenseDate\":\"2026-12-24\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.totalAmountPaise").value(9000))
                .andExpect(jsonPath("$.splits[0].memberId").value(parcelMemberId));

        // 4. Add mistake expense then VOID it (non-manager blocked with 403)
        MvcResult mistakeRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/daily-parcel")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"amountPaise\":8000,\"title\":\"Duplicate Dinner\",\"expenseDate\":\"2026-12-24\"}"))
                .andExpect(status().isCreated())
                .andReturn();
        String mistakeId = objectMapper.readTree(mistakeRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/" + mistakeId + "/void")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"Not mine\"}"))
                .andExpect(status().isForbidden());

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/" + mistakeId + "/void")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"Duplicate entry\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VOIDED"))
                .andExpect(jsonPath("$.voidReason").value("Duplicate entry"));

        // 5. Verify Rahul's live balance: Opening -1500 + Rent 1500 + Cooking 500 = +500 OWES
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.openingBalancePaise").value(-150000))
                .andExpect(jsonPath("$.summary.rentChargesPaise").value(150000))
                .andExpect(jsonPath("$.summary.cookingChargesPaise").value(50000))
                .andExpect(jsonPath("$.summary.netBalancePaise").value(50000))
                .andExpect(jsonPath("$.summary.balanceStatus").value("OWES"));

        // 6. Verify room dashboard: Vikram owes 1500 rent + 90 lunch (voided 80 excluded!) = 1590
        MvcResult dashRes = mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.members.length()").value(6))
                .andReturn();
        JsonNode dashJson = objectMapper.readTree(dashRes.getResponse().getContentAsString());
        JsonNode vikramNode = null;
        for (JsonNode m : dashJson.get("members")) {
            if (parcelMemberId.equals(m.get("memberId").asString())) {
                vikramNode = m;
                break;
            }
        }
        assertThat(vikramNode).isNotNull();
        assertThat(vikramNode.get("summary").get("parcelChargesPaise").asLong()).isEqualTo(9000L);
        assertThat(vikramNode.get("summary").get("netBalancePaise").asLong()).isEqualTo(159000L);

        // Audit logs recorded rent, cooking, parcels, and void action
        assertThat(auditLogRepository.findByRoomIdOrderByCreatedAtDesc(UUID.fromString(roomId)))
                .anyMatch(a -> "VOIDED".equals(a.getAction()) && "EXPENSE".equals(a.getEntityType()));
    }

    private String addMember(String roomId, String managerToken, String name, boolean cooking, boolean parcel) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/members")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"%s","inCookingGroup":%s,"usesDailyParcel":%s}
                                """.formatted(name, cooking, parcel)))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("id").asString();
    }

    private String registerAndGetToken(String name, String email) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"%s","email":"%s","password":"Password123"}
                                """.formatted(name, email)))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("accessToken").asString();
    }
}
