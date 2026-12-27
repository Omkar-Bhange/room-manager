import '../../../core/network/api_client.dart';
import '../../auth/data/auth_models.dart';
import 'room_life_models.dart';

class RoomLifeRepository {
  RoomLifeRepository({required this._api});

  final ApiClient _api;

  // ── Profile ───────────────────────────────────────────────────────────────
  Future<UserProfile> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    try {
      final res = await _api.dio.patch<Map<String, dynamic>>(
        '/api/v1/users/me',
        data: {
          'name': ?name,
          'phone': ?phone,
          'avatarUrl': ?avatarUrl,
        },
      );
      return UserProfile.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/users/me/change-password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  // ── Member Detailed Ledger ────────────────────────────────────────────────
  Future<MemberLedgerDetail> getMemberLedgerDetail(String roomId, String memberId) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/members/$memberId/ledger-detail',
      );
      return MemberLedgerDetail.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  // ── Duties (Daily Water & Weekly Sunday Garbage) ─────────────────────────
  Future<DutyBoard> getDutyBoard(String roomId, String dutyType) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>('/api/v1/rooms/$roomId/duties/$dutyType');
      return DutyBoard.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<DutyBoard> markDutyDone(String roomId, String dutyType, {String? note}) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/duties/$dutyType/done',
        data: {'note': ?note},
      );
      return DutyBoard.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<DutyBoard> skipDutyAbsent(
    String roomId,
    String dutyType, {
    bool moveAbsentToBack = false,
    String? note,
  }) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/duties/$dutyType/skip-absent',
        data: {
          'moveAbsentToBack': moveAbsentToBack,
          'note': ?note,
        },
      );
      return DutyBoard.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  // ── 24-Hour Notice Board ──────────────────────────────────────────────────
  Future<List<RoomNotice>> listNotices(String roomId) async {
    try {
      final res = await _api.dio.get<List<dynamic>>('/api/v1/rooms/$roomId/notices');
      return (res.data ?? const [])
          .map((e) => RoomNotice.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomNotice> postNotice(String roomId, String message) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/notices',
        data: {'message': message.trim()},
      );
      return RoomNotice.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> deleteNotice(String roomId, String noticeId) async {
    try {
      await _api.dio.delete<dynamic>('/api/v1/rooms/$roomId/notices/$noticeId');
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  // ── WhatsApp-Style Polls ──────────────────────────────────────────────────
  Future<List<RoomPoll>> listPolls(String roomId) async {
    try {
      final res = await _api.dio.get<List<dynamic>>('/api/v1/rooms/$roomId/polls');
      return (res.data ?? const [])
          .map((e) => RoomPoll.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomPoll> createPoll({
    required String roomId,
    required String question,
    required List<String> options,
    required bool allowMultiple,
  }) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/polls',
        data: {
          'question': question.trim(),
          'options': options,
          'allowMultiple': allowMultiple,
        },
      );
      return RoomPoll.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomPoll> votePoll(String roomId, String pollId, List<String> optionIds) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/polls/$pollId/vote',
        data: {'optionIds': optionIds},
      );
      return RoomPoll.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomPoll> closePoll(String roomId, String pollId) async {
    try {
      final res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/polls/$pollId/close',
      );
      return RoomPoll.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }
}
