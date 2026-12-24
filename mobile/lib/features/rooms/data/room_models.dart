class RoomMember {
  const RoomMember({
    required this.id,
    required this.roomId,
    this.userId,
    required this.linkedToAccount,
    required this.name,
    this.phone,
    required this.role,
    required this.inCookingGroup,
    required this.usesDailyParcel,
    required this.active,
  });

  final String id;
  final String roomId;
  final String? userId;
  final bool linkedToAccount;
  final String name;
  final String? phone;
  final String role;
  final bool inCookingGroup;
  final bool usesDailyParcel;
  final bool active;

  bool get isManager => role == 'MANAGER';

  factory RoomMember.fromJson(Map<String, dynamic> json) => RoomMember(
        id: json['id'] as String,
        roomId: json['roomId'] as String,
        userId: json['userId'] as String?,
        linkedToAccount: json['linkedToAccount'] as bool? ?? (json['userId'] != null),
        name: json['name'] as String,
        phone: json['phone'] as String?,
        role: json['role'] as String,
        inCookingGroup: json['inCookingGroup'] as bool? ?? true,
        usesDailyParcel: json['usesDailyParcel'] as bool? ?? false,
        active: json['active'] as bool? ?? true,
      );
}

class RoomSummary {
  const RoomSummary({
    required this.roomId,
    required this.name,
    required this.currency,
    required this.monthlyRentPaise,
    required this.rentDueDay,
    this.defaultParcelRatePaise,
    required this.myMemberId,
    required this.myRole,
    this.inviteCode,
  });

  final String roomId;
  final String name;
  final String currency;
  final int monthlyRentPaise;
  final int rentDueDay;
  final int? defaultParcelRatePaise;
  final String myMemberId;
  final String myRole;
  final String? inviteCode;

  bool get isManager => myRole == 'MANAGER';

  factory RoomSummary.fromJson(Map<String, dynamic> json) => RoomSummary(
        roomId: json['roomId'] as String,
        name: json['name'] as String,
        currency: json['currency'] as String? ?? 'INR',
        monthlyRentPaise: (json['monthlyRentPaise'] as num).toInt(),
        rentDueDay: (json['rentDueDay'] as num).toInt(),
        defaultParcelRatePaise: (json['defaultParcelRatePaise'] as num?)?.toInt(),
        myMemberId: json['myMemberId'] as String,
        myRole: json['myRole'] as String,
        inviteCode: json['inviteCode'] as String?,
      );
}

class RoomDetail {
  const RoomDetail({
    required this.id,
    required this.name,
    required this.currency,
    required this.monthlyRentPaise,
    required this.rentDueDay,
    this.defaultParcelRatePaise,
    required this.managerUserId,
    this.inviteCode,
    required this.myMemberId,
    required this.myRole,
    required this.members,
  });

  final String id;
  final String name;
  final String currency;
  final int monthlyRentPaise;
  final int rentDueDay;
  final int? defaultParcelRatePaise;
  final String managerUserId;
  final String? inviteCode;
  final String myMemberId;
  final String myRole;
  final List<RoomMember> members;

  bool get isManager => myRole == 'MANAGER';

  factory RoomDetail.fromJson(Map<String, dynamic> json) => RoomDetail(
        id: json['id'] as String,
        name: json['name'] as String,
        currency: json['currency'] as String? ?? 'INR',
        monthlyRentPaise: (json['monthlyRentPaise'] as num).toInt(),
        rentDueDay: (json['rentDueDay'] as num).toInt(),
        defaultParcelRatePaise: (json['defaultParcelRatePaise'] as num?)?.toInt(),
        managerUserId: json['managerUserId'] as String,
        inviteCode: json['inviteCode'] as String?,
        myMemberId: json['myMemberId'] as String,
        myRole: json['myRole'] as String,
        members: (json['members'] as List<dynamic>? ?? const [])
            .map((e) => RoomMember.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
