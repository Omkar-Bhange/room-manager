class OpeningBalanceEntry {
  const OpeningBalanceEntry({
    required this.id,
    required this.roomId,
    required this.memberId,
    required this.memberName,
    required this.category,
    required this.amountPaise,
    required this.asOfDate,
    required this.note,
    this.proofUrl,
    required this.locked,
    required this.confirmedByMember,
  });

  final String id;
  final String roomId;
  final String memberId;
  final String memberName;
  final String category;
  final int amountPaise;
  final DateTime asOfDate;
  final String note;
  final String? proofUrl;
  final bool locked;
  final bool confirmedByMember;

  factory OpeningBalanceEntry.fromJson(Map<String, dynamic> json) => OpeningBalanceEntry(
        id: json['id'] as String,
        roomId: json['roomId'] as String,
        memberId: json['memberId'] as String,
        memberName: json['memberName'] as String,
        category: json['category'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        asOfDate: DateTime.parse(json['asOfDate'] as String),
        note: json['note'] as String,
        proofUrl: json['proofUrl'] as String?,
        locked: json['locked'] as bool? ?? false,
        confirmedByMember: json['confirmedByMember'] as bool? ?? false,
      );
}
