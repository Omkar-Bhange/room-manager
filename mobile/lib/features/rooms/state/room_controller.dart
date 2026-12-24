import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../data/room_models.dart';
import '../data/room_repository.dart';

class RoomController extends ChangeNotifier {
  RoomController({
    required RoomRepository roomRepository,
    required TokenStorage tokenStorage,
  })  : _repo = roomRepository,
        _storage = tokenStorage;

  final RoomRepository _repo;
  final TokenStorage _storage;

  List<RoomSummary> _rooms = const [];
  RoomDetail? _activeRoom;
  bool _isLoading = false;
  bool _isBusy = false;
  String? _error;

  List<RoomSummary> get rooms => _rooms;
  RoomDetail? get activeRoom => _activeRoom;
  bool get isLoading => _isLoading;
  bool get isBusy => _isBusy;
  String? get error => _error;

  void reset() {
    _rooms = const [];
    _activeRoom = null;
    _error = null;
    _isLoading = false;
    _isBusy = false;
    notifyListeners();
  }

  Future<void> loadRooms({bool autoSelectLast = true}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _rooms = await _repo.listMyRooms();
      if (autoSelectLast && _activeRoom == null && _rooms.isNotEmpty) {
        final lastId = await _storage.getLastRoomId();
        final target = _rooms.firstWhere(
          (r) => r.roomId == lastId,
          orElse: () => _rooms.first,
        );
        _activeRoom = await _repo.getRoomDetail(target.roomId);
      }
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> selectRoom(String roomId) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      _activeRoom = await _repo.getRoomDetail(roomId);
      await _storage.saveLastRoomId(roomId);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> refreshActiveRoom() async {
    final current = _activeRoom;
    if (current == null) return;
    try {
      _activeRoom = await _repo.getRoomDetail(current.id);
      _rooms = await _repo.listMyRooms();
      notifyListeners();
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
    }
  }

  Future<RoomDetail?> createRoom({
    required String name,
    required int monthlyRentPaise,
    required int rentDueDay,
    int? defaultParcelRatePaise,
    bool managerInCookingGroup = true,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final created = await _repo.createRoom(
        name: name,
        monthlyRentPaise: monthlyRentPaise,
        rentDueDay: rentDueDay,
        defaultParcelRatePaise: defaultParcelRatePaise,
        managerInCookingGroup: managerInCookingGroup,
      );
      _activeRoom = created;
      await _storage.saveLastRoomId(created.id);
      _rooms = await _repo.listMyRooms();
      return created;
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<RoomDetail?> joinRoom({
    required String inviteCode,
    String? claimMemberId,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final joined = await _repo.joinRoom(
        inviteCode: inviteCode,
        claimMemberId: claimMemberId,
      );
      _activeRoom = joined;
      await _storage.saveLastRoomId(joined.id);
      _rooms = await _repo.listMyRooms();
      return joined;
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> addMember({
    required String name,
    String? phone,
    required bool inCookingGroup,
    required bool usesDailyParcel,
  }) async {
    final room = _activeRoom;
    if (room == null) return false;
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.addMember(
        roomId: room.id,
        name: name,
        phone: phone,
        inCookingGroup: inCookingGroup,
        usesDailyParcel: usesDailyParcel,
      );
      _activeRoom = await _repo.getRoomDetail(room.id);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> updateMemberFlags({
    required String memberId,
    bool? inCookingGroup,
    bool? usesDailyParcel,
  }) async {
    final room = _activeRoom;
    if (room == null) return false;
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await _repo.updateMember(
        roomId: room.id,
        memberId: memberId,
        inCookingGroup: inCookingGroup,
        usesDailyParcel: usesDailyParcel,
      );
      _activeRoom = await _repo.getRoomDetail(room.id);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void leaveToHub() {
    _activeRoom = null;
    notifyListeners();
  }
}
