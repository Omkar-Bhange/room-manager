import '../../../core/network/api_client.dart';
import '../../../core/utils/money.dart';
import 'opening_balance_models.dart';

class OpeningBalanceRepository {
  OpeningBalanceRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<List<OpeningBalanceEntry>> list(String roomId) async {
    try {
      final response = await _api.dio.get<List<dynamic>>(
        '/api/v1/rooms/$roomId/opening-balances',
      );
      return (response.data ?? const [])
          .map((e) => OpeningBalanceEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<OpeningBalanceEntry> create({
    required String roomId,
    required String memberId,
    required String category,
    required int amountPaise,
    required DateTime asOfDate,
    required String note,
  }) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/opening-balances',
        data: {
          'memberId': memberId,
          'category': category,
          'amountPaise': amountPaise,
          'asOfDate': Money.formatIsoDate(asOfDate),
          'note': note.trim(),
        },
      );
      return OpeningBalanceEntry.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<OpeningBalanceEntry> update({
    required String roomId,
    required String id,
    required String category,
    required int amountPaise,
    required DateTime asOfDate,
    required String note,
  }) async {
    try {
      final response = await _api.dio.patch<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/opening-balances/$id',
        data: {
          'category': category,
          'amountPaise': amountPaise,
          'asOfDate': Money.formatIsoDate(asOfDate),
          'note': note.trim(),
        },
      );
      return OpeningBalanceEntry.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<OpeningBalanceEntry> confirm(String roomId, String id) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/opening-balances/$id/confirm',
      );
      return OpeningBalanceEntry.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<OpeningBalanceEntry> lock(String roomId, String id) async {
    try {
      final response = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/opening-balances/$id/lock',
      );
      return OpeningBalanceEntry.fromJson(response.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }
}
