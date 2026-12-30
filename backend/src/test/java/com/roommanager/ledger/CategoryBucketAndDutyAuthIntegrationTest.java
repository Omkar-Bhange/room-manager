package com.roommanager.ledger;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.YearMonth;

import org.junit.jupiter.api.AfterEach;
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
import com.roommanager.duty.repository.DutyLogRepository;
import com.roommanager.duty.repository.DutyQueueRepository;
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.opening.repository.OpeningBalanceRepository;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.ledger.refund.repository.RefundRepository;
import com.roommanager.ledger.transfer.repository.CategoryTransferRepository;
import com.roommanager.notification.repository.NotificationRepository;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.repository.RoomRepository;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class CategoryBucketAndDutyAuthIntegrationTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;
    @Autowired private DutyLogRepository dutyLogRepository;
    @Autowired private DutyQueueRepository dutyQueueRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private CategoryTransferRepository transferRepository;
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
    @AfterEach
    void cleanDb() {
        dutyLogRepository.deleteAll();
        dutyQueueRepository.deleteAll();
        notificationRepository.deleteAll();
        transferRepository.deleteAll();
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
    void separateCategoryAccountsKeepCookingDueWhenAdvanceRentIsPaidAndSupportTransfers() throws Exception {
        String managerToken = register("Manager", "mgr.bucket@example.com");
        String rahulToken = register("Rahul", "rahul.bucket@example.com");

        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Flat 202\",\"monthlyRentPaise\":340000,\"rentDueDay\":1}"))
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
        String rahulId = objectMapper.readTree(joinRes.getResponse().getContentAsString()).get("myMemberId").asString();

        // Charge Rahul ₹400 for COOKING
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "category": "COOKING",
                                  "periodType": "WEEKLY",
                                  "periodLabel": "2026-W52",
                                  "title": "Cooking share",
                                  "totalAmountPaise": 40000,
                                  "splitMode": "SINGLE_MEMBER",
                                  "selectedMemberIds": ["%s"],
                                  "expenseDate": "2026-12-28"
                                }
                                """.formatted(rahulId)))
                .andExpect(status().isCreated());

        // Rahul pays ₹1,700 for NEXT MONTH ROOM RENT (advance!)
        String nextMonth = YearMonth.now().plusMonths(1).toString();
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "amountPaise": 170000,
                                  "bucket": "RENT",
                                  "billingMonth": "%s",
                                  "method": "UPI",
                                  "note": "Advance room rent for next month",
                                  "autoVerify": true
                                }
                                """.formatted(rahulId, nextMonth)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.billingMonth").value(nextMonth));

        // Room dashboard Total To Collect MUST stay ₹400 (NOT drop to ₹0 when advance rent is added!)
        // AND expose exact per-bucket, per-month highlights for the roommate dashboard!
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalToCollectPaise").value(40000))
                .andExpect(jsonPath("$.totalAdvanceCreditPaise").value(170000))
                .andExpect(jsonPath("$.netRoomPositionPaise").value(-130000))
                .andExpect(jsonPath("$.members[?(@.name=='Rahul')].bucketMonthHighlights[?(@.bucket=='RENT')].billingMonth").value(nextMonth))
                .andExpect(jsonPath("$.members[?(@.name=='Rahul')].bucketMonthHighlights[?(@.bucket=='COOKING')].netPaise").value(40000));

        // Verify separate buckets: COOKING is still +₹400 DUE, RENT is -₹1,700 ADVANCE!
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/members/" + rahulId + "/ledger-detail")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.totalBucketDuePaise").value(40000))
                .andExpect(jsonPath("$.summary.totalBucketAdvancePaise").value(170000))
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-130000))
                .andExpect(jsonPath("$.summary.bucketBalances[?(@.bucket=='COOKING')].amountDuePaise").value(40000))
                .andExpect(jsonPath("$.summary.bucketBalances[?(@.bucket=='RENT')].advanceCreditPaise").value(170000))
                .andExpect(jsonPath("$.entries[?(@.entryType=='PAYMENT')].isAdvance").value(true))
                .andExpect(jsonPath("$.entries[?(@.entryType=='PAYMENT')].billingMonth").value(nextMonth))
                .andExpect(jsonPath("$.entries[?(@.entryType=='PAYMENT')].runningBalanceSummary").value("Room Rent Bal: ₹0.00 → ₹1700.00 adv"))
                .andExpect(jsonPath("$.entries[?(@.entryType=='EXPENSE')].runningBalanceSummary").value("Cooking Bal: ₹0.00 → ₹400.00 due"));

        // Trying to withdraw ₹400 advance from COOKING fails because the advance is in RENT!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "amountPaise": 40000,
                                  "refundType": "ADVANCE_WITHDRAWAL",
                                  "bucket": "COOKING",
                                  "method": "UPI",
                                  "reason": "Need money back"
                                }
                                """))
                .andExpect(status().isConflict());

        // Manager transfers ₹400 from RENT advance -> COOKING due
        MvcResult transferRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/transfers")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "fromBucket": "RENT",
                                  "toBucket": "COOKING",
                                  "amountPaise": 40000,
                                  "fromMonth": "%s",
                                  "note": "Adjust cooking due from rent advance"
                                }
                                """.formatted(rahulId, nextMonth)))
                .andExpect(status().isCreated())
                .andReturn();
        String transferId = objectMapper.readTree(transferRes.getResponse().getContentAsString()).get("id").asString();

        // After transfer: COOKING = ₹0 SETTLED, RENT = ₹1,300 ADVANCE, net STILL -₹1,300!
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/members/" + rahulId + "/ledger-detail")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.totalBucketDuePaise").value(0))
                .andExpect(jsonPath("$.summary.totalBucketAdvancePaise").value(130000))
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-130000))
                .andExpect(jsonPath("$.summary.bucketBalances[?(@.bucket=='COOKING')].netBalancePaise").value(0))
                .andExpect(jsonPath("$.summary.bucketBalances[?(@.bucket=='RENT')].advanceCreditPaise").value(130000));

        // Void transfer restores COOKING = +₹400 and RENT = -₹1,700
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/transfers/" + transferId + "/void")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"Keep rent advance separate\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VOIDED"));

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/members/" + rahulId + "/ledger-detail")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.totalBucketDuePaise").value(40000))
                .andExpect(jsonPath("$.summary.totalBucketAdvancePaise").value(170000));
    }

    @Test
    void onlyAssignedMemberOrManagerCanUpdateWaterAndGarbageDutyTurns() throws Exception {
        String managerToken = register("Omkar", "mgr.duty@example.com");
        String rahulToken = register("Rahul", "rahul.duty@example.com");
        String amolToken = register("Amol", "amol.duty@example.com");

        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Room 303\",\"monthlyRentPaise\":900000,\"rentDueDay\":1}"))
                .andExpect(status().isCreated())
                .andReturn();
        JsonNode roomJson = objectMapper.readTree(roomRes.getResponse().getContentAsString());
        String roomId = roomJson.get("id").asString();
        String inviteCode = roomJson.get("inviteCode").asString();

        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"inviteCode\":\"" + inviteCode + "\"}"))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/v1/rooms/join")
                        .header("Authorization", "Bearer " + amolToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"inviteCode\":\"" + inviteCode + "\"}"))
                .andExpect(status().isOk());

        // Queue is [Omkar (mgr), Rahul, Amol]. Rahul CANNOT mark Omkar's WATER or GARBAGE turn!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isForbidden());
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/GARBAGE/skip-absent")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isForbidden());

        // Manager marks own WATER turn done -> Rahul is now current turn!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Rahul"));

        // Amol CANNOT mark Rahul's turn done or skip!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + amolToken))
                .andExpect(status().isForbidden());
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/skip-absent")
                        .header("Authorization", "Bearer " + amolToken))
                .andExpect(status().isForbidden());

        // Rahul CAN mark his own turn done!
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Amol"));

        // Manager CAN also mark Amol's turn done (override)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/duties/WATER/done")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.currentTurn.name").value("Omkar"));
    }

    private String register(String name, String email) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"" + name + "\",\"email\":\"" + email + "\",\"password\":\"Password123\"}"))
                .andExpect(status().isCreated())
                .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("accessToken").asString();
    }
}
