import '../../../core/network/api_client.dart';
import 'room_models.dart';

class RoomRepository {
  RoomRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<RoomSummary>> listMyRooms() async {
    try {
      final response = await _api.dio.get<List<dynamic>>('/api/v1/rooms');
      return (response.data ?? const [])
          .map((e) => RoomSummary.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomDetail> createRoom({
    required String name,
    required int monthlyRentPaise,
    required int rentDueDay,
    int? defaultParcelRatePaise,
    bool managerInCookingGroup = true,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms',
        data: {
          'name': name.trim(),
          'monthlyRentPaise': monthlyRentPaise,
          'rentDueDay': rentDueDay,
          'defaultParcelRatePaise': ?defaultParcelRatePaise,
          'managerInCookingGroup': managerInCookingGroup,
        },
      );
      return RoomDetail.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomDetail> joinRoom({
    required String inviteCode,
    String? claimMemberId,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/join',
        data: {
          'inviteCode': inviteCode.trim().toUpperCase(),
          if (claimMemberId != null && claimMemberId.trim().isNotEmpty)
            'claimMemberId': claimMemberId.trim(),
        },
      );
      return RoomDetail.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomDetail> getRoomDetail(String roomId) async {
    try {
      final response = await _api.dio.get<Map<String, dynamic>>('/api/v1/rooms/$roomId');
      return RoomDetail.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomMember> addMember({
    required String roomId,
    required String name,
    String? phone,
    required bool inCookingGroup,
    required bool usesDailyParcel,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/members',
        data: {
          'name': name.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'inCookingGroup': inCookingGroup,
          'usesDailyParcel': usesDailyParcel,
        },
      );
      return RoomMember.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<RoomMember> updateMember({
    required String roomId,
    required String memberId,
    bool? inCookingGroup,
    bool? usesDailyParcel,
    bool? active,
  }) async {
    try {
      final response = await _api.dio.patch<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/members/$memberId',
        data: {
          'inCookingGroup': ?inCookingGroup,
          'usesDailyParcel': ?usesDailyParcel,
          'active': ?active,
        },
      );
      return RoomMember.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }
}
