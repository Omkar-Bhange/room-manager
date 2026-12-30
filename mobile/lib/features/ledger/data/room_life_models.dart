import 'ledger_models.dart';

class MemberWeekSummary {
  const MemberWeekSummary({
    required this.weekLabel,
    required this.weekStart,
    required this.weekEnd,
    required this.chargedPaise,
    required this.outOfPocketCreditPaise,
    required this.netWeekPaise,
    required this.itemCount,
  });

  final String weekLabel;
  final DateTime weekStart;
  final DateTime weekEnd;
  final int chargedPaise;
  final int outOfPocketCreditPaise;
  final int netWeekPaise;
  final int itemCount;

  factory MemberWeekSummary.fromJson(Map<String, dynamic> json) => MemberWeekSummary(
        weekLabel: json['weekLabel'] as String,
        weekStart: DateTime.parse(json['weekStart'] as String),
        weekEnd: DateTime.parse(json['weekEnd'] as String),
        chargedPaise: (json['chargedPaise'] as num).toInt(),
        outOfPocketCreditPaise: (json['outOfPocketCreditPaise'] as num).toInt(),
        netWeekPaise: (json['netWeekPaise'] as num).toInt(),
        itemCount: (json['itemCount'] as num).toInt(),
      );
}

class MemberMonthBucketSummary {
  const MemberMonthBucketSummary({
    required this.billingMonth,
    required this.monthLabel,
    required this.bucket,
    required this.bucketLabel,
    required this.openingPaise,
    required this.chargesPaise,
    required this.verifiedPaymentsPaise,
    required this.verifiedRefundsPaise,
    required this.transfersOutPaise,
    required this.transfersInPaise,
    required this.netPaise,
    required this.isAdvanceMonth,
  });

  final String billingMonth;
  final String monthLabel;
  final String bucket;
  final String bucketLabel;
  final int openingPaise;
  final int chargesPaise;
  final int verifiedPaymentsPaise;
  final int verifiedRefundsPaise;
  final int transfersOutPaise;
  final int transfersInPaise;
  final int netPaise;
  final bool isAdvanceMonth;

  factory MemberMonthBucketSummary.fromJson(Map<String, dynamic> json) =>
      MemberMonthBucketSummary(
        billingMonth: json['billingMonth'] as String,
        monthLabel: json['monthLabel'] as String? ?? json['billingMonth'] as String,
        bucket: json['bucket'] as String,
        bucketLabel: json['bucketLabel'] as String? ?? json['bucket'] as String,
        openingPaise: (json['openingPaise'] as num? ?? 0).toInt(),
        chargesPaise: (json['chargesPaise'] as num? ?? 0).toInt(),
        verifiedPaymentsPaise: (json['verifiedPaymentsPaise'] as num? ?? 0).toInt(),
        verifiedRefundsPaise: (json['verifiedRefundsPaise'] as num? ?? 0).toInt(),
        transfersOutPaise: (json['transfersOutPaise'] as num? ?? 0).toInt(),
        transfersInPaise: (json['transfersInPaise'] as num? ?? 0).toInt(),
        netPaise: (json['netPaise'] as num? ?? 0).toInt(),
        isAdvanceMonth: json['isAdvanceMonth'] as bool? ?? false,
      );
}

class MemberStatementItem {
  const MemberStatementItem({
    required this.id,
    required this.entryType,
    required this.category,
    this.billingMonth,
    this.monthLabel,
    this.isAdvance = false,
    required this.title,
    required this.totalBillPaise,
    required this.memberSharePaise,
    required this.signedEffectPaise,
    required this.splitCount,
    required this.status,
    this.note,
    this.proofUrl,
    required this.date,
    required this.occurredAt,
    this.balanceBeforePaise,
    this.balanceAfterPaise,
    this.runningBalanceSummary,
  });

  final String id;
  final String entryType;
  final String category;
  final String? billingMonth;
  final String? monthLabel;
  final bool isAdvance;
  final String title;
  final int totalBillPaise;
  final int memberSharePaise;
  final int signedEffectPaise;
  final int splitCount;
  final String status;
  final String? note;
  final String? proofUrl;
  final DateTime date;
  final DateTime occurredAt;
  final int? balanceBeforePaise;
  final int? balanceAfterPaise;
  final String? runningBalanceSummary;

  factory MemberStatementItem.fromJson(Map<String, dynamic> json) => MemberStatementItem(
        id: json['id'] as String,
        entryType: json['entryType'] as String,
        category: json['category'] as String,
        billingMonth: json['billingMonth'] as String?,
        monthLabel: json['monthLabel'] as String?,
        isAdvance: json['isAdvance'] as bool? ?? false,
        title: json['title'] as String,
        totalBillPaise: (json['totalBillPaise'] as num).toInt(),
        memberSharePaise: (json['memberSharePaise'] as num).toInt(),
        signedEffectPaise: (json['signedEffectPaise'] as num).toInt(),
        splitCount: (json['splitCount'] as num).toInt(),
        status: json['status'] as String,
        note: json['note'] as String?,
        proofUrl: json['proofUrl'] as String?,
        date: DateTime.parse(json['date'] as String),
        occurredAt: DateTime.parse(json['occurredAt'] as String),
        balanceBeforePaise: (json['balanceBeforePaise'] as num?)?.toInt(),
        balanceAfterPaise: (json['balanceAfterPaise'] as num?)?.toInt(),
        runningBalanceSummary: json['runningBalanceSummary'] as String?,
      );
}

class MemberLedgerDetail {
  const MemberLedgerDetail({
    required this.memberId,
    required this.name,
    this.phone,
    this.avatarUrl,
    required this.role,
    required this.inCookingGroup,
    required this.usesDailyParcel,
    required this.summary,
    required this.weeklyCooking,
    this.monthlyBreakdown = const [],
    required this.entries,
  });

  final String memberId;
  final String name;
  final String? phone;
  final String? avatarUrl;
  final String role;
  final bool inCookingGroup;
  final bool usesDailyParcel;
  final MemberLedgerSummary summary;
  final List<MemberWeekSummary> weeklyCooking;
  final List<MemberMonthBucketSummary> monthlyBreakdown;
  final List<MemberStatementItem> entries;

  factory MemberLedgerDetail.fromJson(Map<String, dynamic> json) => MemberLedgerDetail(
        memberId: json['memberId'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        avatarUrl: json['avatarUrl'] as String?,
        role: json['role'] as String,
        inCookingGroup: json['inCookingGroup'] as bool? ?? true,
        usesDailyParcel: json['usesDailyParcel'] as bool? ?? false,
        summary: MemberLedgerSummary.fromJson(json['summary'] as Map<String, dynamic>),
        weeklyCooking: (json['weeklyCooking'] as List<dynamic>? ?? const [])
            .map((e) => MemberWeekSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
        monthlyBreakdown: (json['monthlyBreakdown'] as List<dynamic>? ?? const [])
            .map((e) => MemberMonthBucketSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
        entries: (json['entries'] as List<dynamic>? ?? const [])
            .map((e) => MemberStatementItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class QueueMember {
  const QueueMember({
    required this.memberId,
    required this.name,
    this.phone,
    required this.position,
  });

  final String memberId;
  final String name;
  final String? phone;
  final int position;

  factory QueueMember.fromJson(Map<String, dynamic> json) => QueueMember(
        memberId: json['memberId'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        position: (json['position'] as num).toInt(),
      );
}

class DutyLogItem {
  const DutyLogItem({
    required this.id,
    required this.scheduledMemberName,
    this.actualMemberName,
    required this.dutyDate,
    required this.status,
    this.note,
  });

  final String id;
  final String scheduledMemberName;
  final String? actualMemberName;
  final DateTime dutyDate;
  final String status;
  final String? note;

  factory DutyLogItem.fromJson(Map<String, dynamic> json) => DutyLogItem(
        id: json['id'] as String,
        scheduledMemberName: json['scheduledMemberName'] as String,
        actualMemberName: json['actualMemberName'] as String?,
        dutyDate: DateTime.parse(json['dutyDate'] as String),
        status: json['status'] as String,
        note: json['note'] as String?,
      );
}

class DutyBoard {
  const DutyBoard({
    required this.dutyType,
    required this.scheduleLabel,
    required this.nextDueDate,
    this.currentTurn,
    required this.queue,
    required this.recentLogs,
  });

  final String dutyType;
  final String scheduleLabel;
  final DateTime nextDueDate;
  final QueueMember? currentTurn;
  final List<QueueMember> queue;
  final List<DutyLogItem> recentLogs;

  factory DutyBoard.fromJson(Map<String, dynamic> json) => DutyBoard(
        dutyType: json['dutyType'] as String,
        scheduleLabel: json['scheduleLabel'] as String,
        nextDueDate: DateTime.parse(json['nextDueDate'] as String),
        currentTurn: json['currentTurn'] == null
            ? null
            : QueueMember.fromJson(json['currentTurn'] as Map<String, dynamic>),
        queue: (json['queue'] as List<dynamic>? ?? const [])
            .map((e) => QueueMember.fromJson(e as Map<String, dynamic>))
            .toList(),
        recentLogs: (json['recentLogs'] as List<dynamic>? ?? const [])
            .map((e) => DutyLogItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class RoomNotice {
  const RoomNotice({
    required this.id,
    required this.authorMemberId,
    required this.authorName,
    required this.message,
    required this.createdAt,
    required this.expiresAt,
    required this.canDelete,
  });

  final String id;
  final String authorMemberId;
  final String authorName;
  final String message;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool canDelete;

  factory RoomNotice.fromJson(Map<String, dynamic> json) => RoomNotice(
        id: json['id'] as String,
        authorMemberId: json['authorMemberId'] as String,
        authorName: json['authorName'] as String,
        message: json['message'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        expiresAt: DateTime.parse(json['expiresAt'] as String),
        canDelete: json['canDelete'] as bool? ?? false,
      );
}

class PollOptionItem {
  const PollOptionItem({
    required this.id,
    required this.text,
    required this.voteCount,
    required this.voterNames,
  });

  final String id;
  final String text;
  final int voteCount;
  final List<String> voterNames;

  factory PollOptionItem.fromJson(Map<String, dynamic> json) => PollOptionItem(
        id: json['id'] as String,
        text: json['text'] as String,
        voteCount: (json['voteCount'] as num).toInt(),
        voterNames: (json['voterNames'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class RoomPoll {
  const RoomPoll({
    required this.id,
    required this.createdByName,
    required this.question,
    required this.allowMultiple,
    required this.closed,
    required this.createdAt,
    required this.totalVotes,
    required this.myVotedOptionIds,
    required this.options,
  });

  final String id;
  final String createdByName;
  final String question;
  final bool allowMultiple;
  final bool closed;
  final DateTime createdAt;
  final int totalVotes;
  final List<String> myVotedOptionIds;
  final List<PollOptionItem> options;

  factory RoomPoll.fromJson(Map<String, dynamic> json) => RoomPoll(
        id: json['id'] as String,
        createdByName: json['createdByName'] as String,
        question: json['question'] as String,
        allowMultiple: json['allowMultiple'] as bool? ?? false,
        closed: json['closed'] as bool? ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
        totalVotes: (json['totalVotes'] as num).toInt(),
        myVotedOptionIds: (json['myVotedOptionIds'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        options: (json['options'] as List<dynamic>? ?? const [])
            .map((e) => PollOptionItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
