package com.roommanager.ledger;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.TestPropertySource;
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
@TestPropertySource(properties = "app.upload.dir=target/test-uploads")
class Phase5FeaturesIntegrationTest {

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
    void notificationsTimelineAuditLogsAndWhatsAppSummariesWorkEndToEnd() throws Exception {
        String managerToken = registerAndGetToken("Omkar", "omkar.p5@example.com");
        String rahulToken = registerAndGetToken("Rahul", "rahul.p5@example.com");
        String outsiderToken = registerAndGetToken("Outsider", "outsider.p5@example.com");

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

        // Opening balance -> notifies Rahul
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/opening-balances")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "memberId": "%s",
                                  "category": "GENERAL",
                                  "amountPaise": 50000,
                                  "asOfDate": "2026-12-01",
                                  "note": "Old balance"
                                }
                                """.formatted(rahulMemberId)))
                .andExpect(status().isCreated());

        // Monthly rent -> notifies Rahul (₹1,500)
        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/expenses/monthly-rent")
                        .header("Authorization", "Bearer " + managerToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"periodLabel\":\"2026-12\"}"))
                .andExpect(status().isCreated());

        // Payment submitted -> notifies Manager; verified -> notifies Rahul
        MvcResult payRes = mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments")
                        .header("Authorization", "Bearer " + rahulToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"amountPaise\":100000,\"method\":\"UPI\"}"))
                .andExpect(status().isCreated())
                .andReturn();
        String paymentId = objectMapper.readTree(payRes.getResponse().getContentAsString()).get("id").asString();

        mockMvc.perform(get("/api/v1/notifications/unread-count")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount").value(1));

        mockMvc.perform(post("/api/v1/rooms/" + roomId + "/payments/" + paymentId + "/verify")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk());

        // Rahul should have 3 unread notifications: OPENING_BALANCE_SET, EXPENSE_ADDED, PAYMENT_VERIFIED
        mockMvc.perform(get("/api/v1/notifications/unread-count")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount").value(3));

        mockMvc.perform(post("/api/v1/notifications/read-all")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.markedRead").value(3));

        mockMvc.perform(get("/api/v1/notifications/unread-count")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.unreadCount").value(0));

        // Unified chronological ledger timeline for Rahul: 3 entries (opening, rent share 1500, verified payment -1000)
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/ledger?memberId=" + rahulMemberId)
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3));

        // Filter ledger by type=PAYMENT
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/ledger?type=PAYMENT")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].signedEffectPaise").value(-100000));

        // Audit logs visible to members, blocked for outsiders
        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/audit-logs")
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").isNotEmpty());

        mockMvc.perform(get("/api/v1/rooms/" + roomId + "/audit-logs")
                        .header("Authorization", "Bearer " + outsiderToken))
                .andExpect(status().isForbidden());

        // WhatsApp room & member summaries (separate buckets: Rent Due ₹1500, General Advance ₹500)
        MvcResult roomSummary = mockMvc.perform(get("/api/v1/rooms/" + roomId + "/summary/whatsapp")
                        .header("Authorization", "Bearer " + managerToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(objectMapper.readTree(roomSummary.getResponse().getContentAsString()).get("message").asString())
                .contains("Room 302")
                .contains("Rahul")
                .contains("Due ₹1500.00 | Separate Advance ₹500.00")
                .contains("Total To Collect: ₹3000.00")
                .contains("Advance Credit Held: ₹500.00");

        MvcResult memberSummary = mockMvc.perform(get("/api/v1/rooms/" + roomId + "/summary/whatsapp/" + rahulMemberId)
                        .header("Authorization", "Bearer " + rahulToken))
                .andExpect(status().isOk())
                .andReturn();
        assertThat(objectMapper.readTree(memberSummary.getResponse().getContentAsString()).get("message").asString())
                .contains("Opening Balance: ₹500.00")
                .contains("Rent: ₹1500.00")
                .contains("Verified Paid: -₹1000.00")
                .contains("Due ₹1500.00 | Separate Advance ₹500.00");
    }

    @Test
    void proofImageUploadValidatesMimeAndServesFile() throws Exception {
        String token = registerAndGetToken("Uploader", "upload.p5@example.com");

        MockMultipartFile validPng = new MockMultipartFile(
                "file", "receipt.png", "image/png", new byte[]{(byte) 0x89, 'P', 'N', 'G', 1, 2, 3});

        MvcResult uploadRes = mockMvc.perform(multipart("/api/v1/uploads/proof")
                        .file(validPng)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.contentType").value("image/png"))
                .andExpect(jsonPath("$.url").isNotEmpty())
                .andReturn();

        String url = objectMapper.readTree(uploadRes.getResponse().getContentAsString()).get("url").asString();
        mockMvc.perform(get(url).header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(content().contentType("image/png"));

        // Reject disallowed file type
        MockMultipartFile badFile = new MockMultipartFile(
                "file", "evil.exe", "application/octet-stream", "nope".getBytes());
        mockMvc.perform(multipart("/api/v1/uploads/proof")
                        .file(badFile)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isBadRequest());

        // Reject invalid filename format
        mockMvc.perform(get("/api/v1/uploads/not-a-uuid.txt")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isBadRequest());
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
