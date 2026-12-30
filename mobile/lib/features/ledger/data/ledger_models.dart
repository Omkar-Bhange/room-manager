class BucketBalanceSummary {
  const BucketBalanceSummary({
    required this.bucket,
    required this.label,
    required this.openingBalancePaise,
    required this.chargesPaise,
    required this.verifiedPaymentsPaise,
    required this.pendingPaymentsPaise,
    required this.verifiedRefundsPaise,
    required this.pendingRefundsPaise,
    required this.transfersOutPaise,
    required this.transfersInPaise,
    required this.netBalancePaise,
    required this.amountDuePaise,
    required this.advanceCreditPaise,
    required this.balanceStatus,
  });

  final String bucket;
  final String label;
  final int openingBalancePaise;
  final int chargesPaise;
  final int verifiedPaymentsPaise;
  final int pendingPaymentsPaise;
  final int verifiedRefundsPaise;
  final int pendingRefundsPaise;
  final int transfersOutPaise;
  final int transfersInPaise;
  final int netBalancePaise;
  final int amountDuePaise;
  final int advanceCreditPaise;
  final String balanceStatus; // OWES | SETTLED | ADVANCE_CREDIT

  factory BucketBalanceSummary.fromJson(Map<String, dynamic> json) => BucketBalanceSummary(
        bucket: json['bucket'] as String,
        label: json['label'] as String? ?? json['bucket'] as String,
        openingBalancePaise: (json['openingBalancePaise'] as num? ?? 0).toInt(),
        chargesPaise: (json['chargesPaise'] as num? ?? 0).toInt(),
        verifiedPaymentsPaise: (json['verifiedPaymentsPaise'] as num? ?? 0).toInt(),
        pendingPaymentsPaise: (json['pendingPaymentsPaise'] as num? ?? 0).toInt(),
        verifiedRefundsPaise: (json['verifiedRefundsPaise'] as num? ?? 0).toInt(),
        pendingRefundsPaise: (json['pendingRefundsPaise'] as num? ?? 0).toInt(),
        transfersOutPaise: (json['transfersOutPaise'] as num? ?? 0).toInt(),
        transfersInPaise: (json['transfersInPaise'] as num? ?? 0).toInt(),
        netBalancePaise: (json['netBalancePaise'] as num? ?? 0).toInt(),
        amountDuePaise: (json['amountDuePaise'] as num? ?? 0).toInt(),
        advanceCreditPaise: (json['advanceCreditPaise'] as num? ?? 0).toInt(),
        balanceStatus: json['balanceStatus'] as String? ?? 'SETTLED',
      );
}

class MemberLedgerSummary {
  const MemberLedgerSummary({
    required this.memberId,
    required this.openingBalancePaise,
    required this.rentChargesPaise,
    required this.electricityChargesPaise,
    required this.cookingChargesPaise,
    required this.parcelChargesPaise,
    required this.otherChargesPaise,
    required this.totalChargedPaise,
    required this.verifiedPaymentsPaise,
    required this.pendingPaymentsPaise,
    required this.verifiedRefundsPaise,
    required this.pendingRefundsPaise,
    this.transfersOutPaise = 0,
    this.transfersInPaise = 0,
    required this.netBalancePaise,
    required this.amountDuePaise,
    required this.advanceCreditPaise,
    this.totalBucketDuePaise = 0,
    this.totalBucketAdvancePaise = 0,
    required this.balanceStatus,
    this.bucketBalances = const [],
  });

  final String memberId;
  final int openingBalancePaise;
  final int rentChargesPaise;
  final int electricityChargesPaise;
  final int cookingChargesPaise;
  final int parcelChargesPaise;
  final int otherChargesPaise;
  final int totalChargedPaise;
  final int verifiedPaymentsPaise;
  final int pendingPaymentsPaise;
  final int verifiedRefundsPaise;
  final int pendingRefundsPaise;
  final int transfersOutPaise;
  final int transfersInPaise;
  final int netBalancePaise;
  final int amountDuePaise;
  final int advanceCreditPaise;
  final int totalBucketDuePaise;
  final int totalBucketAdvancePaise;
  final String balanceStatus; // OWES | SETTLED | ADVANCE_CREDIT
  final List<BucketBalanceSummary> bucketBalances;

  BucketBalanceSummary? bucketOf(String key) {
    for (final b in bucketBalances) {
      if (b.bucket == key) return b;
    }
    return null;
  }

  /// True when the member simultaneously owes in one category (e.g. Cooking)
  /// AND holds advance credit in another category (e.g. Room Rent).
  bool get hasMixedBalances => totalBucketDuePaise > 0 && totalBucketAdvancePaise > 0;

  factory MemberLedgerSummary.fromJson(Map<String, dynamic> json) => MemberLedgerSummary(
        memberId: json['memberId'] as String,
        openingBalancePaise: (json['openingBalancePaise'] as num).toInt(),
        rentChargesPaise: (json['rentChargesPaise'] as num).toInt(),
        electricityChargesPaise: (json['electricityChargesPaise'] as num).toInt(),
        cookingChargesPaise: (json['cookingChargesPaise'] as num).toInt(),
        parcelChargesPaise: (json['parcelChargesPaise'] as num).toInt(),
        otherChargesPaise: (json['otherChargesPaise'] as num).toInt(),
        totalChargedPaise: (json['totalChargedPaise'] as num).toInt(),
        verifiedPaymentsPaise: (json['verifiedPaymentsPaise'] as num).toInt(),
        pendingPaymentsPaise: (json['pendingPaymentsPaise'] as num).toInt(),
        verifiedRefundsPaise: (json['verifiedRefundsPaise'] as num).toInt(),
        pendingRefundsPaise: (json['pendingRefundsPaise'] as num).toInt(),
        transfersOutPaise: (json['transfersOutPaise'] as num? ?? 0).toInt(),
        transfersInPaise: (json['transfersInPaise'] as num? ?? 0).toInt(),
        netBalancePaise: (json['netBalancePaise'] as num).toInt(),
        amountDuePaise: (json['amountDuePaise'] as num).toInt(),
        advanceCreditPaise: (json['advanceCreditPaise'] as num).toInt(),
        totalBucketDuePaise: (json['totalBucketDuePaise'] as num? ?? json['amountDuePaise'] as num).toInt(),
        totalBucketAdvancePaise:
            (json['totalBucketAdvancePaise'] as num? ?? json['advanceCreditPaise'] as num).toInt(),
        balanceStatus: json['balanceStatus'] as String,
        bucketBalances: (json['bucketBalances'] as List<dynamic>? ?? const [])
            .map((e) => BucketBalanceSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BucketMonthTag {
  const BucketMonthTag({
    required this.bucket,
    required this.bucketLabel,
    required this.billingMonth,
    required this.monthLabel,
    required this.netPaise,
    required this.isAdvanceMonth,
  });

  final String bucket;
  final String bucketLabel;
  final String billingMonth;
  final String monthLabel;
  final int netPaise;
  final bool isAdvanceMonth;

  factory BucketMonthTag.fromJson(Map<String, dynamic> json) => BucketMonthTag(
        bucket: json['bucket'] as String,
        bucketLabel: json['bucketLabel'] as String? ?? json['bucket'] as String,
        billingMonth: json['billingMonth'] as String,
        monthLabel: json['monthLabel'] as String? ?? json['billingMonth'] as String,
        netPaise: (json['netPaise'] as num? ?? 0).toInt(),
        isAdvanceMonth: json['isAdvanceMonth'] as bool? ?? false,
      );
}

class MemberBalance {
  const MemberBalance({
    required this.memberId,
    required this.name,
    this.phone,
    this.avatarUrl,
    required this.role,
    required this.inCookingGroup,
    required this.usesDailyParcel,
    required this.active,
    required this.summary,
    this.bucketMonthHighlights = const [],
  });

  final String memberId;
  final String name;
  final String? phone;
  final String? avatarUrl;
  final String role;
  final bool inCookingGroup;
  final bool usesDailyParcel;
  final bool active;
  final MemberLedgerSummary summary;
  final List<BucketMonthTag> bucketMonthHighlights;

  factory MemberBalance.fromJson(Map<String, dynamic> json) => MemberBalance(
        memberId: json['memberId'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        avatarUrl: json['avatarUrl'] as String?,
        role: json['role'] as String,
        inCookingGroup: json['inCookingGroup'] as bool? ?? true,
        usesDailyParcel: json['usesDailyParcel'] as bool? ?? false,
        active: json['active'] as bool? ?? true,
        summary: MemberLedgerSummary.fromJson(json['summary'] as Map<String, dynamic>),
        bucketMonthHighlights: (json['bucketMonthHighlights'] as List<dynamic>? ?? const [])
            .map((e) => BucketMonthTag.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class RoomBalanceDashboard {
  const RoomBalanceDashboard({
    required this.roomId,
    required this.roomName,
    required this.currency,
    required this.totalToCollectPaise,
    required this.totalAdvanceCreditPaise,
    required this.netRoomPositionPaise,
    required this.totalPendingPaymentsPaise,
    required this.totalPendingRefundsPaise,
    required this.members,
  });

  final String roomId;
  final String roomName;
  final String currency;
  final int totalToCollectPaise;
  final int totalAdvanceCreditPaise;
  final int netRoomPositionPaise;
  final int totalPendingPaymentsPaise;
  final int totalPendingRefundsPaise;
  final List<MemberBalance> members;

  factory RoomBalanceDashboard.fromJson(Map<String, dynamic> json) => RoomBalanceDashboard(
        roomId: json['roomId'] as String,
        roomName: json['roomName'] as String,
        currency: json['currency'] as String? ?? 'INR',
        totalToCollectPaise: (json['totalToCollectPaise'] as num).toInt(),
        totalAdvanceCreditPaise: (json['totalAdvanceCreditPaise'] as num).toInt(),
        netRoomPositionPaise: (json['netRoomPositionPaise'] as num).toInt(),
        totalPendingPaymentsPaise: (json['totalPendingPaymentsPaise'] as num).toInt(),
        totalPendingRefundsPaise: (json['totalPendingRefundsPaise'] as num).toInt(),
        members: (json['members'] as List<dynamic>? ?? const [])
            .map((e) => MemberBalance.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PaymentItem {
  const PaymentItem({
    required this.id,
    required this.roomId,
    required this.memberId,
    required this.memberName,
    required this.amountPaise,
    required this.bucket,
    this.billingMonth,
    required this.method,
    this.transactionRef,
    this.proofUrl,
    required this.status,
    this.rejectionReason,
    this.voidReason,
    required this.paidAt,
    this.note,
  });

  final String id;
  final String roomId;
  final String memberId;
  final String memberName;
  final int amountPaise;
  final String bucket;
  final String? billingMonth;
  final String method;
  final String? transactionRef;
  final String? proofUrl;
  final String status;
  final String? rejectionReason;
  final String? voidReason;
  final DateTime paidAt;
  final String? note;

  factory PaymentItem.fromJson(Map<String, dynamic> json) => PaymentItem(
        id: json['id'] as String,
        roomId: json['roomId'] as String,
        memberId: json['memberId'] as String,
        memberName: json['memberName'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        bucket: json['bucket'] as String,
        billingMonth: json['billingMonth'] as String?,
        method: json['method'] as String,
        transactionRef: json['transactionRef'] as String?,
        proofUrl: json['proofUrl'] as String?,
        status: json['status'] as String,
        rejectionReason: json['rejectionReason'] as String?,
        voidReason: json['voidReason'] as String?,
        paidAt: DateTime.parse(json['paidAt'] as String),
        note: json['note'] as String?,
      );
}

class RefundItem {
  const RefundItem({
    required this.id,
    required this.roomId,
    required this.memberId,
    required this.memberName,
    required this.amountPaise,
    required this.refundType,
    this.bucket = 'GENERAL',
    this.billingMonth,
    required this.method,
    this.transactionRef,
    this.proofUrl,
    required this.status,
    required this.reason,
    this.rejectionReason,
    this.voidReason,
    required this.refundedAt,
  });

  final String id;
  final String roomId;
  final String memberId;
  final String memberName;
  final int amountPaise;
  final String refundType;
  final String bucket;
  final String? billingMonth;
  final String method;
  final String? transactionRef;
  final String? proofUrl;
  final String status;
  final String reason;
  final String? rejectionReason;
  final String? voidReason;
  final DateTime refundedAt;

  factory RefundItem.fromJson(Map<String, dynamic> json) => RefundItem(
        id: json['id'] as String,
        roomId: json['roomId'] as String,
        memberId: json['memberId'] as String,
        memberName: json['memberName'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        refundType: json['refundType'] as String,
        bucket: json['bucket'] as String? ?? 'GENERAL',
        billingMonth: json['billingMonth'] as String?,
        method: json['method'] as String,
        transactionRef: json['transactionRef'] as String?,
        proofUrl: json['proofUrl'] as String?,
        status: json['status'] as String,
        reason: json['reason'] as String,
        rejectionReason: json['rejectionReason'] as String?,
        voidReason: json['voidReason'] as String?,
        refundedAt: DateTime.parse(json['refundedAt'] as String),
      );
}

class LedgerTimelineEntry {
  const LedgerTimelineEntry({
    required this.id,
    required this.entryType,
    required this.title,
    required this.categoryOrSubType,
    this.billingMonth,
    this.monthLabel,
    this.isAdvance = false,
    this.memberId,
    this.memberName,
    required this.amountPaise,
    required this.signedEffectPaise,
    required this.status,
    this.note,
    this.proofUrl,
    required this.occurredAt,
  });

  final String id;
  final String entryType;
  final String title;
  final String categoryOrSubType;
  final String? billingMonth;
  final String? monthLabel;
  final bool isAdvance;
  final String? memberId;
  final String? memberName;
  final int amountPaise;
  final int signedEffectPaise;
  final String status;
  final String? note;
  final String? proofUrl;
  final DateTime occurredAt;

  factory LedgerTimelineEntry.fromJson(Map<String, dynamic> json) => LedgerTimelineEntry(
        id: json['id'] as String,
        entryType: json['entryType'] as String,
        title: json['title'] as String,
        categoryOrSubType: json['categoryOrSubType'] as String,
        billingMonth: json['billingMonth'] as String?,
        monthLabel: json['monthLabel'] as String?,
        isAdvance: json['isAdvance'] as bool? ?? false,
        memberId: json['memberId'] as String?,
        memberName: json['memberName'] as String?,
        amountPaise: (json['amountPaise'] as num).toInt(),
        signedEffectPaise: (json['signedEffectPaise'] as num).toInt(),
        status: json['status'] as String,
        note: json['note'] as String?,
        proofUrl: json['proofUrl'] as String?,
        occurredAt: DateTime.parse(json['occurredAt'] as String),
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    this.roomId,
    required this.type,
    required this.title,
    required this.body,
    this.referenceId,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String? roomId;
  final String type;
  final String title;
  final String body;
  final String? referenceId;
  final bool read;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'] as String,
        roomId: json['roomId'] as String?,
        type: json['type'] as String,
        title: json['title'] as String,
        body: json['body'] as String,
        referenceId: json['referenceId'] as String?,
        read: json['read'] as bool? ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}
