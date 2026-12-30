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
class PaymentAndRefundIntegrationTest {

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
    void paymentApprovalAdvanceWithdrawalTemporaryPayoutAndVoidFlow() throws Exception {
        String managerToken = registerAndGetToken("Omkar", "omkar.pay@example.com");
        String rahulToken = registerAndGetToken("Rahul", "rahul.pay@example.com");

        // Setup room with 2 members (₹3,000 monthly rent -> ₹1,500 each)
        MvcResult roomRes = mockMvc.perform(post("/api/v1/rooms")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Room 302\",\"monthlyRentPaise\":300000,\"rentDueDay\":1}"))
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

        // Generate monthly rent: Rahul owes ₹1,500
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isCreated());

        // 1. Rahul submits ₹3,000 UPI payment (PENDING — must NOT reduce balance yet!)
        MvcResult payRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "amountPaise": 300000,
                                  "bucket": "RENT",
                                  "method": "UPI",
                                  "transactionRef": "UTR123456789",
                                  "note": "Dec rent + advance"
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andReturn();
        String paymentId = objectMapper.readTree(payRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(150000))
                .andExpect(jsonPath("$.summary.pendingPaymentsPaise").value(300000));

        // Non-manager cannot verify own payment
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments/" + paymentId + "/verify")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isForbidden());

        // Manager sees pending queue and verifies -> Rahul now has -₹1,500 advance credit!
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/payments/pending")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1));

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments/" + paymentId + "/verify")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VERIFIED"));

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-150000))
                .andExpect(jsonPath("$.summary.advanceCreditPaise").value(150000))
                .andExpect(jsonPath("$.summary.balanceStatus").value("ADVANCE_CREDIT"));

        // 2. Reject over-withdrawal: Rahul tries taking back ₹2,000 when only ₹1,500 advance credit exists -> 409
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "amountPaise": 200000,
                                  "refundType": "ADVANCE_WITHDRAWAL",
                                  "bucket": "RENT",
                                  "method": "UPI",
                                  "reason": "Need urgent cash"
                                }
                                """))
                .andExpect(status().isConflict());

        // 3. Valid advance take-back: Rahul requests ₹1,000 back (PENDING -> balance stays -₹1,500 until verified)
        MvcResult refRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "amountPaise": 100000,
                                  "refundType": "ADVANCE_WITHDRAWAL",
                                  "bucket": "RENT",
                                  "method": "UPI",
                                  "reason": "Need ₹1,000 for travel"
                                }
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andReturn();
        String refundId = objectMapper.readTree(refRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-150000))
                .andExpect(jsonPath("$.summary.pendingRefundsPaise").value(100000));

        // Manager verifies refund -> Rahul now has -₹500 advance credit (-1500 + 1000 = -500)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds/" + refundId + "/verify")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VERIFIED"));

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-50000))
                .andExpect(jsonPath("$.summary.verifiedRefundsPaise").value(100000))
                .andExpect(jsonPath("$.summary.advanceCreditPaise").value(50000));

        // 4. Flexible TEMPORARY_PAYOUT: Manager gives Rahul ₹700 cash -> balance flips to +₹200 OWES!
        MvcResult payoutRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "amountPaise": 70000,
                                  "refundType": "TEMPORARY_PAYOUT",
                                  "method": "CASH",
                                  "reason": "Temporary emergency cash"
                                }
                                """.formatted(rahulMemberId)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("VERIFIED"))
                .andReturn();
        String payoutId = objectMapper.readTree(payoutRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(20000))
                .andExpect(jsonPath("$.summary.balanceStatus").value("OWES"));

        // 5. Voiding the payout reverses its effect immediately back to -₹500 advance credit
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/refunds/" + payoutId + "/void")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"Entered by mistake\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("VOIDED"));

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/balances/me")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.summary.netBalancePaise").value(-50000))
                .andExpect(jsonPath("$.summary.balanceStatus").value("ADVANCE_CREDIT"));

        // 6. Reject pending payment flow
        MvcResult badPayRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"amountPaise\":50000,\"method\":\"UPI\"}"))
                .andExpect(status().isCreated())
                .andReturn();
        String badPayId = objectMapper.readTree(badPayRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments/" + badPayId + "/reject")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"Not received in bank yet\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("REJECTED"))
                .andExpect(jsonPath("$.rejectionReason").value("Not received in bank yet"));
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
