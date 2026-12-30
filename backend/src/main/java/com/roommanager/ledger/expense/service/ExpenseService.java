package com.roommanager.ledger.expense.service;

import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.roommanager.audit.service.AuditLogService;
import com.roommanager.auth.security.AuthenticatedUser;
import com.roommanager.common.error.ApiException;
import com.roommanager.ledger.engine.MoneyFormatter;
import com.roommanager.ledger.engine.SplitCalculator;
import com.roommanager.ledger.engine.SplitCalculator.SplitAllocation;
import com.roommanager.ledger.expense.dto.CreateExpenseRequest;
import com.roommanager.ledger.expense.dto.ExpenseResponse;
import com.roommanager.ledger.expense.dto.ExpenseSplitResponse;
import com.roommanager.ledger.expense.dto.GenerateMonthlyRentRequest;
import com.roommanager.ledger.expense.dto.QuickParcelRequest;
import com.roommanager.ledger.expense.dto.VoidExpenseRequest;
import com.roommanager.ledger.expense.entity.Expense;
import com.roommanager.ledger.expense.entity.ExpenseSplit;
import com.roommanager.ledger.expense.repository.ExpenseRepository;
import com.roommanager.ledger.expense.repository.ExpenseSplitRepository;
import com.roommanager.ledger.model.BillingMonthUtil;
import com.roommanager.ledger.model.ExpenseCategory;
import com.roommanager.ledger.model.ExpenseStatus;
import com.roommanager.ledger.model.MemberRole;
import com.roommanager.ledger.model.PaymentBucket;
import com.roommanager.ledger.model.PaymentMethod;
import com.roommanager.ledger.model.PeriodType;
import com.roommanager.ledger.model.SplitMode;
import com.roommanager.ledger.model.TransferStatus;
import com.roommanager.ledger.payment.entity.Payment;
import com.roommanager.ledger.payment.repository.PaymentRepository;
import com.roommanager.notification.service.NotificationService;
import com.roommanager.room.entity.Member;
import com.roommanager.room.entity.Room;
import com.roommanager.room.repository.MemberRepository;
import com.roommanager.room.service.RoomAccessService;

@Service
public class ExpenseService {

    private final ExpenseRepository expenseRepository;
    private final ExpenseSplitRepository expenseSplitRepository;
    private final PaymentRepository paymentRepository;
    private final MemberRepository memberRepository;
    private final RoomAccessService roomAccessService;
    private final AuditLogService auditLogService;
    private final NotificationService notificationService;

    public ExpenseService(
            ExpenseRepository expenseRepository,
            ExpenseSplitRepository expenseSplitRepository,
            PaymentRepository paymentRepository,
            MemberRepository memberRepository,
            RoomAccessService roomAccessService,
            AuditLogService auditLogService,
            NotificationService notificationService
    ) {
        this.expenseRepository = expenseRepository;
        this.expenseSplitRepository = expenseSplitRepository;
        this.paymentRepository = paymentRepository;
        this.memberRepository = memberRepository;
        this.roomAccessService = roomAccessService;
        this.auditLogService = auditLogService;
        this.notificationService = notificationService;
    }

    @Transactional
    public ExpenseResponse createExpense(UUID roomId, CreateExpenseRequest request, AuthenticatedUser currentUser) {
        roomAccessService.requireManager(roomId, currentUser.id());

        List<Member> activeMembers = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        Map<UUID, Member> memberMap = new HashMap<>();
        for (Member m : activeMembers) {
            memberMap.put(m.getId(), m);
        }

        List<SplitAllocation> allocations = computeAllocations(request, memberMap);
        validateSplitMembersExist(allocations, memberMap);

        ExpenseResponse response = persistExpenseWithSplits(
                roomId,
                currentUser.id(),
                request.category(),
                request.periodType(),
                request.periodLabel(),
                request.title(),
                request.totalAmountPaise(),
                request.splitMode(),
                request.expenseDate(),
                request.note(),
                request.proofUrl(),
                allocations,
                memberMap
        );

        // If a roommate (not the manager) paid out of pocket, credit them with a verified payment automatically.
        if (request.paidByMemberId() != null) {
            Member payer = memberMap.get(request.paidByMemberId());
            if (payer == null) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Selected payer is not an active member of this room");
            }
            if (payer.getRole() != MemberRole.MANAGER) {
                Instant now = Instant.now();
                PaymentBucket bucket = switch (request.category()) {
                    case RENT -> PaymentBucket.RENT;
                    case ELECTRICITY -> PaymentBucket.ELECTRICITY;
                    case COOKING -> PaymentBucket.COOKING;
                    case PARCEL -> PaymentBucket.PARCEL;
                    case OTHER -> PaymentBucket.GENERAL;
                };
                String creditMonth = BillingMonthUtil.fromPeriodLabelOrDate(request.periodLabel(), request.expenseDate());
                Payment credit = paymentRepository.save(Payment.builder()
                        .roomId(roomId)
                        .member(payer)
                        .amountPaise(request.totalAmountPaise())
                        .bucket(bucket)
                        .billingMonth(creditMonth)
                        .method(PaymentMethod.CASH)
                        .status(TransferStatus.VERIFIED)
                        .paidAt(now)
                        .submittedBy(currentUser.id())
                        .verifiedAt(now)
                        .verifiedBy(currentUser.id())
                        .note("Out-of-pocket purchase: " + request.title())
                        .build());

                auditLogService.record(
                        roomId,
                        currentUser.id(),
                        "PAYMENT",
                        credit.getId(),
                        "VERIFIED",
                        "Credited " + payer.getName() + " " + MoneyFormatter.formatInr(credit.getAmountPaise())
                                + " for out-of-pocket purchase \"" + request.title() + "\""
                );

                notificationService.notifyUser(
                        roomId,
                        payer.getUserId(),
                        "PAYMENT_VERIFIED",
                        "Purchase credit applied",
                        "You were credited " + MoneyFormatter.formatInr(credit.getAmountPaise())
                                + " for buying \"" + request.title() + "\".",
                        credit.getId()
                );
            }
        }

        return response;
    }

    @Transactional
    public ExpenseResponse generateMonthlyRent(
            UUID roomId,
            GenerateMonthlyRentRequest request,
            AuthenticatedUser currentUser
    ) {
        Member manager = roomAccessService.requireManager(roomId, currentUser.id());
        Room room = manager.getRoom();

        List<Member> activeMembers = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        if (activeMembers.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, "No active members found in this room");
        }

        long totalRent = request.totalAmountPaise() != null ? request.totalAmountPaise() : room.getMonthlyRentPaise();
        if (totalRent <= 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Monthly rent amount must be greater than zero");
        }

        Map<UUID, Member> memberMap = new HashMap<>();
        List<UUID> memberIds = new ArrayList<>(activeMembers.size());
        for (Member m : activeMembers) {
            memberMap.put(m.getId(), m);
            memberIds.add(m.getId());
        }

        List<SplitAllocation> allocations = safeSplit(() -> SplitCalculator.splitEqually(totalRent, memberIds));
        YearMonth ym = YearMonth.parse(request.periodLabel());
        LocalDate expenseDate = request.expenseDate() != null
                ? request.expenseDate()
                : ym.atDay(Math.min(room.getRentDueDay(), ym.lengthOfMonth()));
        String title = request.title() != null ? request.title() : "Monthly Rent - " + request.periodLabel();

        return persistExpenseWithSplits(
                roomId,
                currentUser.id(),
                ExpenseCategory.RENT,
                PeriodType.MONTHLY,
                request.periodLabel(),
                title,
                totalRent,
                SplitMode.EQUAL_SELECTED,
                expenseDate,
                request.note(),
                request.proofUrl(),
                allocations,
                memberMap
        );
    }

    @Transactional
    public ExpenseResponse addDailyParcel(UUID roomId, QuickParcelRequest request, AuthenticatedUser currentUser) {
        Member manager = roomAccessService.requireManager(roomId, currentUser.id());
        Room room = manager.getRoom();

        List<Member> activeMembers = memberRepository.findByRoomIdAndActiveTrueOrderByJoinedAtAsc(roomId);
        Member target;
        if (request.memberId() != null) {
            target = activeMembers.stream()
                    .filter(m -> m.getId().equals(request.memberId()))
                    .findFirst()
                    .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Selected member is not active in this room"));
        } else {
            List<Member> parcelMembers = activeMembers.stream()
                    .filter(Member::isUsesDailyParcel)
                    .toList();
            if (parcelMembers.isEmpty()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "No member is marked for daily parcels. Pass memberId explicitly or update member settings.");
            }
            if (parcelMembers.size() > 1) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Multiple members use daily parcels. Please specify memberId.");
            }
            target = parcelMembers.getFirst();
        }

        Long amount = request.amountPaise() != null ? request.amountPaise() : room.getDefaultParcelRatePaise();
        if (amount == null || amount <= 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Parcel amount is required (no default parcel rate set for this room)");
        }

        LocalDate expenseDate = request.expenseDate() != null ? request.expenseDate() : LocalDate.now();
        String title = request.title() != null ? request.title() : "Daily Parcel - " + target.getName();
        List<SplitAllocation> allocations = safeSplit(() -> SplitCalculator.singleMemberSplit(amount, target.getId()));

        return persistExpenseWithSplits(
                roomId,
                currentUser.id(),
                ExpenseCategory.PARCEL,
                PeriodType.DAILY,
                expenseDate.toString(),
                title,
                amount,
                SplitMode.SINGLE_MEMBER,
                expenseDate,
                request.note(),
                request.proofUrl(),
                allocations,
                Map.of(target.getId(), target)
        );
    }

    @Transactional(readOnly = true)
    public List<ExpenseResponse> listExpenses(
            UUID roomId,
            ExpenseCategory category,
            ExpenseStatus status,
            String periodLabel,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        String cleanPeriod = periodLabel == null || periodLabel.isBlank() ? null : periodLabel.trim();

        List<Expense> expenses = expenseRepository.searchByRoom(roomId, category, status, cleanPeriod);
        if (expenses.isEmpty()) {
            return List.of();
        }

        List<UUID> ids = expenses.stream().map(Expense::getId).toList();
        Map<UUID, List<ExpenseSplitResponse>> splitsByExpense = new HashMap<>();
        for (ExpenseSplit split : expenseSplitRepository.findByExpenseIdsWithMember(ids)) {
            splitsByExpense
                    .computeIfAbsent(split.getExpense().getId(), ignored -> new ArrayList<>())
                    .add(ExpenseSplitResponse.from(split));
        }

        return expenses.stream()
                .map(e -> ExpenseResponse.from(e, splitsByExpense.getOrDefault(e.getId(), List.of())))
                .toList();
    }

    @Transactional(readOnly = true)
    public ExpenseResponse getExpense(UUID roomId, UUID expenseId, AuthenticatedUser currentUser) {
        roomAccessService.requireActiveMember(roomId, currentUser.id());
        Expense expense = expenseRepository.findByIdAndRoomId(expenseId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Expense not found in this room"));

        List<ExpenseSplitResponse> splits = expenseSplitRepository.findByExpenseIdsWithMember(List.of(expense.getId()))
                .stream()
                .map(ExpenseSplitResponse::from)
                .toList();
        return ExpenseResponse.from(expense, splits);
    }

    @Transactional
    public ExpenseResponse voidExpense(
            UUID roomId,
            UUID expenseId,
            VoidExpenseRequest request,
            AuthenticatedUser currentUser
    ) {
        roomAccessService.requireManager(roomId, currentUser.id());
        Expense expense = expenseRepository.findByIdAndRoomId(expenseId, roomId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Expense not found in this room"));

        if (expense.getStatus() == ExpenseStatus.VOIDED) {
            throw new ApiException(HttpStatus.CONFLICT, "This expense is already voided");
        }

        expense.setStatus(ExpenseStatus.VOIDED);
        expense.setVoidReason(request.reason());
        expense.setVoidedAt(Instant.now());
        expense.setVoidedBy(currentUser.id());
        expense = expenseRepository.save(expense);

        auditLogService.record(
                roomId,
                currentUser.id(),
                "EXPENSE",
                expense.getId(),
                "VOIDED",
                "Voided expense \"" + expense.getTitle() + "\" ("
                        + MoneyFormatter.formatInr(expense.getTotalAmountPaise())
                        + "). Reason: " + request.reason()
        );

        List<ExpenseSplit> splits = expenseSplitRepository.findByExpenseIdsWithMember(List.of(expense.getId()));
        for (ExpenseSplit split : splits) {
            if (!actorIdMatches(split.getMember().getUserId(), currentUser.id())) {
                notificationService.notifyUser(
                        roomId,
                        split.getMember().getUserId(),
                        "EXPENSE_VOIDED",
                        "Expense voided",
                        "\"" + expense.getTitle() + "\" (" + MoneyFormatter.formatInr(expense.getTotalAmountPaise())
                                + ") was voided. Reason: " + request.reason(),
                        expense.getId()
                );
            }
        }
        return ExpenseResponse.from(expense, splits.stream().map(ExpenseSplitResponse::from).toList());
    }

    private ExpenseResponse persistExpenseWithSplits(
            UUID roomId,
            UUID actorId,
            ExpenseCategory category,
            PeriodType periodType,
            String periodLabel,
            String title,
            long totalAmountPaise,
            SplitMode splitMode,
            LocalDate expenseDate,
            String note,
            String proofUrl,
            List<SplitAllocation> allocations,
            Map<UUID, Member> memberMap
    ) {
        if (category == ExpenseCategory.RENT && periodType == PeriodType.MONTHLY
                && expenseRepository.existsByRoomIdAndCategoryAndPeriodTypeAndPeriodLabelAndStatus(
                        roomId, ExpenseCategory.RENT, PeriodType.MONTHLY, periodLabel, ExpenseStatus.ACTIVE)) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Active monthly rent already exists for period " + periodLabel + ". Void it first if you need to regenerate.");
        }

        Expense expense = Expense.builder()
                .roomId(roomId)
                .createdBy(actorId)
                .category(category)
                .periodType(periodType)
                .periodLabel(periodLabel)
                .title(title)
                .totalAmountPaise(totalAmountPaise)
                .splitMode(splitMode)
                .proofUrl(proofUrl)
                .note(note)
                .expenseDate(expenseDate)
                .status(ExpenseStatus.ACTIVE)
                .build();

        try {
            expense = expenseRepository.saveAndFlush(expense);
        } catch (DataIntegrityViolationException ex) {
            throw new ApiException(HttpStatus.CONFLICT,
                    "Active monthly rent already exists for period " + periodLabel);
        }

        List<ExpenseSplit> splitEntities = new ArrayList<>(allocations.size());
        for (SplitAllocation allocation : allocations) {
            splitEntities.add(ExpenseSplit.builder()
                    .expense(expense)
                    .roomId(roomId)
                    .member(memberMap.get(allocation.memberId()))
                    .category(category)
                    .shareAmountPaise(allocation.shareAmountPaise())
                    .build());
        }
        splitEntities = expenseSplitRepository.saveAll(splitEntities);

        auditLogService.record(
                roomId,
                actorId,
                "EXPENSE",
                expense.getId(),
                "CREATED",
                "Added " + category + " expense \"" + title + "\" totaling "
                        + MoneyFormatter.formatInr(totalAmountPaise)
                        + " split across " + allocations.size() + " member(s) [" + periodLabel + "]"
        );

        for (ExpenseSplit split : splitEntities) {
            if (!actorIdMatches(split.getMember().getUserId(), actorId)) {
                notificationService.notifyUser(
                        roomId,
                        split.getMember().getUserId(),
                        "EXPENSE_ADDED",
                        category + " expense added",
                        title + " — Your share: " + MoneyFormatter.formatInr(split.getShareAmountPaise())
                                + " (total " + MoneyFormatter.formatInr(totalAmountPaise)
                                + ", " + allocations.size() + " member(s)).",
                        expense.getId()
                );
            }
        }

        return ExpenseResponse.from(expense, splitEntities.stream().map(ExpenseSplitResponse::from).toList());
    }

    private List<SplitAllocation> computeAllocations(CreateExpenseRequest request, Map<UUID, Member> memberMap) {
        return switch (request.splitMode()) {
            case EQUAL_SELECTED -> safeSplit(() ->
                    SplitCalculator.splitEqually(request.totalAmountPaise(), request.selectedMemberIds()));
            case CUSTOM_AMOUNT -> safeSplit(() ->
                    SplitCalculator.validateCustomSplits(request.totalAmountPaise(), request.customSplits()));
            case SINGLE_MEMBER -> {
                if (request.selectedMemberIds() == null || request.selectedMemberIds().size() != 1) {
                    throw new ApiException(HttpStatus.BAD_REQUEST,
                            "SINGLE_MEMBER split requires exactly one member ID in selectedMemberIds");
                }
                yield safeSplit(() ->
                        SplitCalculator.singleMemberSplit(request.totalAmountPaise(), request.selectedMemberIds().getFirst()));
            }
        };
    }

    private void validateSplitMembersExist(List<SplitAllocation> allocations, Map<UUID, Member> memberMap) {
        for (SplitAllocation allocation : allocations) {
            if (!memberMap.containsKey(allocation.memberId())) {
                throw new ApiException(HttpStatus.BAD_REQUEST,
                        "Member " + allocation.memberId() + " is not an active member of this room");
            }
        }
    }

    private List<SplitAllocation> safeSplit(SplitSupplier supplier) {
        try {
            return supplier.get();
        } catch (IllegalArgumentException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, ex.getMessage());
        }
    }

    private static boolean actorIdMatches(UUID userId, UUID actorId) {
        return userId != null && userId.equals(actorId);
    }

    @FunctionalInterface
    private interface SplitSupplier {
        List<SplitAllocation> get();
    }
}
