import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/network/api_client.dart';
import '../data/ledger_models.dart';
import '../data/ledger_repository.dart';
import '../data/room_life_models.dart';
import '../data/room_life_repository.dart';
import '../data/spending_models.dart';

class LedgerController extends ChangeNotifier {
  LedgerController({required this._repo, this._roomLifeRepo});

  final LedgerRepository _repo;
  final RoomLifeRepository? _roomLifeRepo;

  RoomBalanceDashboard? _dashboard;
  SpendingSummary? _spending;
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
  List<PaymentItem> _pendingPayments = const [];
  List<RefundItem> _pendingRefunds = const [];
  List<LedgerTimelineEntry> _timeline = const [];
  List<AppNotification> _notifications = const [];
  DutyBoard? _waterDuty;
  DutyBoard? _garbageDuty;
  int _unreadCount = 0;

  bool _isLoading = false;
  String? _error;

  RoomBalanceDashboard? get dashboard => _dashboard;
  SpendingSummary? get spending => _spending;
  String get selectedMonth => _selectedMonth;
  List<PaymentItem> get pendingPayments => _pendingPayments;
  List<RefundItem> get pendingRefunds => _pendingRefunds;
  List<LedgerTimelineEntry> get timeline => _timeline;
  List<AppNotification> get notifications => _notifications;
  DutyBoard? get waterDuty => _waterDuty;
  DutyBoard? get garbageDuty => _garbageDuty;
  int get unreadCount => _unreadCount;
  int get pendingApprovalCount => _pendingPayments.length + _pendingRefunds.length;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool isMyWaterTurn(String memberId) => _waterDuty?.currentTurn?.memberId == memberId;
  bool isMyGarbageTurn(String memberId) => _garbageDuty?.currentTurn?.memberId == memberId;

  void reset() {
    _dashboard = null;
    _spending = null;
    _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
    _pendingPayments = const [];
    _pendingRefunds = const [];
    _timeline = const [];
    _notifications = const [];
    _waterDuty = null;
    _garbageDuty = null;
    _unreadCount = 0;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> refreshAll(String roomId, {required bool isManager}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final futures = <Future<void>>[
        _repo.getDashboard(roomId).then((d) => _dashboard = d),
        _repo.getSpendingSummary(roomId, month: _selectedMonth).then((s) => _spending = s),
        _repo.getTimeline(roomId).then((t) => _timeline = t),
        _repo.getUnreadNotificationCount().then((c) => _unreadCount = c),
      ];
      if (_roomLifeRepo != null) {
        final life = _roomLifeRepo;
        futures.add(() async {
          try {
            _waterDuty = await life.getDutyBoard(roomId, 'WATER');
          } catch (_) {}
        }());
        futures.add(() async {
          try {
            _garbageDuty = await life.getDutyBoard(roomId, 'GARBAGE');
          } catch (_) {}
        }());
      }
      if (isManager) {
        futures.add(_repo.getPendingPayments(roomId).then((p) => _pendingPayments = p));
        futures.add(_repo.getPendingRefunds(roomId).then((r) => _pendingRefunds = r));
      } else {
        _pendingPayments = const [];
        _pendingRefunds = const [];
      }
      await Future.wait(futures);
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectSpendingMonth(String roomId, String month) async {
    _selectedMonth = month;
    notifyListeners();
    try {
      _spending = await _repo.getSpendingSummary(roomId, month: month);
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> loadTimelineFiltered(
    String roomId, {
    String? memberId,
    String? type,
    String? status,
  }) async {
    try {
      _timeline = await _repo.getTimeline(
        roomId,
        memberId: memberId,
        type: type,
        status: status,
      );
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> loadNotifications() async {
    try {
      _notifications = await _repo.getNotifications();
      _unreadCount = _notifications.where((n) => !n.read).length;
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<void> markNotificationRead(String id) async {
    await _repo.markNotificationRead(id);
    await loadNotifications();
  }

  Future<void> markAllNotificationsRead() async {
    await _repo.markAllNotificationsRead();
    await loadNotifications();
  }

  void clearError() {
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }
}
