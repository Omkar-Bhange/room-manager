import '../../../core/network/api_client.dart';
import '../../../core/utils/money.dart';
import 'ledger_models.dart';
import 'spending_models.dart';

class LedgerRepository {
  LedgerRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<RoomBalanceDashboard> getDashboard(String roomId) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>('/api/v1/rooms/$roomId/balances');
      return RoomBalanceDashboard.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> createExpense({
    required String roomId,
    required String category,
    required String periodType,
    required String periodLabel,
    required String title,
    required int totalAmountPaise,
    required String splitMode,
    required List<String> selectedMemberIds,
    required DateTime expenseDate,
    String? note,
    String? proofUrl,
    String? paidByMemberId,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/expenses',
        data: {
          'category': category,
          'periodType': periodType,
          'periodLabel': periodLabel,
          'title': title.trim(),
          'totalAmountPaise': totalAmountPaise,
          'splitMode': splitMode,
          'selectedMemberIds': selectedMemberIds,
          'expenseDate': Money.formatIsoDate(expenseDate),
          'note': ?note,
          'proofUrl': ?proofUrl,
          'paidByMemberId': ?paidByMemberId,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<SpendingSummary> getSpendingSummary(String roomId, {String? month}) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/spending/summary',
        queryParameters: {'month': ?month},
      );
      return SpendingSummary.fromJson(res.data!);
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> generateMonthlyRent({
    required String roomId,
    required String periodLabel,
    int? totalAmountPaise,
    String? note,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/expenses/monthly-rent',
        data: {
          'periodLabel': periodLabel,
          'totalAmountPaise': ?totalAmountPaise,
          'note': ?note,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> addDailyParcel({
    required String roomId,
    String? memberId,
    required int amountPaise,
    required String title,
    required DateTime expenseDate,
    String? note,
    String? proofUrl,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/expenses/daily-parcel',
        data: {
          'memberId': ?memberId,
          'amountPaise': amountPaise,
          'title': title.trim(),
          'expenseDate': Money.formatIsoDate(expenseDate),
          'note': ?note,
          'proofUrl': ?proofUrl,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> voidExpense(String roomId, String expenseId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/expenses/$expenseId/void',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> submitPayment({
    required String roomId,
    String? memberId,
    required int amountPaise,
    required String bucket,
    String? billingMonth,
    required String method,
    String? transactionRef,
    String? proofUrl,
    String? note,
    bool? autoVerify,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/payments',
        data: {
          'memberId': ?memberId,
          'amountPaise': amountPaise,
          'bucket': bucket,
          'billingMonth': ?billingMonth,
          'method': method,
          'transactionRef': ?transactionRef,
          'proofUrl': ?proofUrl,
          'note': ?note,
          'autoVerify': ?autoVerify,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<List<PaymentItem>> getPendingPayments(String roomId) async {
    try {
      final res = await _api.dio.get<List<dynamic>>('/api/v1/rooms/$roomId/payments/pending');
      return (res.data ?? const [])
          .map((e) => PaymentItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> verifyPayment(String roomId, String paymentId) async {
    try {
      await _api.dio.post<dynamic>('/api/v1/rooms/$roomId/payments/$paymentId/verify');
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> rejectPayment(String roomId, String paymentId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/payments/$paymentId/reject',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> voidPayment(String roomId, String paymentId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/payments/$paymentId/void',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> submitRefund({
    required String roomId,
    String? memberId,
    required int amountPaise,
    required String refundType,
    String bucket = 'GENERAL',
    String? billingMonth,
    required String method,
    required String reason,
    String? transactionRef,
    String? proofUrl,
    bool? autoVerify,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/refunds',
        data: {
          'memberId': ?memberId,
          'amountPaise': amountPaise,
          'refundType': refundType,
          'bucket': bucket,
          'billingMonth': ?billingMonth,
          'method': method,
          'reason': reason.trim(),
          'transactionRef': ?transactionRef,
          'proofUrl': ?proofUrl,
          'autoVerify': ?autoVerify,
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> createTransfer({
    required String roomId,
    required String memberId,
    required String fromBucket,
    required String toBucket,
    required int amountPaise,
    String? fromMonth,
    String? toMonth,
    required String note,
  }) async {
    try {
      await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/transfers',
        data: {
          'memberId': memberId,
          'fromBucket': fromBucket,
          'toBucket': toBucket,
          'amountPaise': amountPaise,
          'fromMonth': ?fromMonth,
          'toMonth': ?toMonth,
          'note': note.trim(),
        },
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> voidTransfer(String roomId, String transferId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/transfers/$transferId/void',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<List<RefundItem>> getPendingRefunds(String roomId) async {
    try {
      final res = await _api.dio.get<List<dynamic>>('/api/v1/rooms/$roomId/refunds/pending');
      return (res.data ?? const [])
          .map((e) => RefundItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> verifyRefund(String roomId, String refundId) async {
    try {
      await _api.dio.post<dynamic>('/api/v1/rooms/$roomId/refunds/$refundId/verify');
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> rejectRefund(String roomId, String refundId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/refunds/$refundId/reject',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> voidRefund(String roomId, String refundId, String reason) async {
    try {
      await _api.dio.post<dynamic>(
        '/api/v1/rooms/$roomId/refunds/$refundId/void',
        data: {'reason': reason.trim()},
      );
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<List<LedgerTimelineEntry>> getTimeline(
    String roomId, {
    String? memberId,
    String? type,
    String? status,
  }) async {
    try {
      final res = await _api.dio.get<List<dynamic>>(
        '/api/v1/rooms/$roomId/ledger',
        queryParameters: {
          'memberId': ?memberId,
          'type': ?type,
          'status': ?status,
        },
      );
      return (res.data ?? const [])
          .map((e) => LedgerTimelineEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<String> getRoomWhatsAppSummary(String roomId) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>('/api/v1/rooms/$roomId/summary/whatsapp');
      return (res.data?['message'] as String?) ?? '';
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<String> getMemberWhatsAppSummary(String roomId, String memberId) async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>(
        '/api/v1/rooms/$roomId/summary/whatsapp/$memberId',
      );
      return (res.data?['message'] as String?) ?? '';
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<List<AppNotification>> getNotifications({bool unreadOnly = false}) async {
    try {
      final res = await _api.dio.get<List<dynamic>>(
        '/api/v1/notifications',
        queryParameters: unreadOnly ? {'unreadOnly': true} : null,
      );
      return (res.data ?? const [])
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<int> getUnreadNotificationCount() async {
    try {
      final res = await _api.dio.get<Map<String, dynamic>>('/api/v1/notifications/unread-count');
      return (res.data?['unreadCount'] as num?)?.toInt() ?? 0;
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _api.dio.post<dynamic>('/api/v1/notifications/$id/read');
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _api.dio.post<dynamic>('/api/v1/notifications/read-all');
    } catch (e) {
      throw ApiClient.mapError(e);
    }
  }
}
