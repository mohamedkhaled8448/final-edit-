import 'package:flutter/material.dart';
import '../models/room.dart';
import '../services/notification_service.dart';
import '../core/api/api_service.dart';

/// Model for a room booking, used internally by [RoomProvider].
class RoomBooking {
  final String id;
  final String roomId;
  final String roomName;
  final String userId;
  final String userName;
  final DateTime startTime;
  final DateTime endTime;
  final String status;

  const RoomBooking({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.userId,
    required this.userName,
    required this.startTime,
    required this.endTime,
    this.status = 'active',
  });

  factory RoomBooking.fromJson(Map<String, dynamic> json) {
    print("📋 PARSING BOOKING JSON: $json");

    String rId = '';
    String rName = '';
    if (json['room'] is Map) {
      rId = json['room']['_id']?.toString() ?? json['room']['id']?.toString() ?? '';
      rName = json['room']['name']?.toString() ?? '';
    } else {
      rId = json['roomId']?.toString() ?? json['room']?.toString() ?? '';
    }
    // Check for a top-level roomName field as well
    if (rName.isEmpty && json['roomName'] != null) {
      rName = json['roomName'].toString();
    }
    // Fallback: show the roomId so user never sees "Unknown Room"
    if (rName.isEmpty) {
      rName = rId.isNotEmpty ? 'Room $rId' : 'Unknown Room';
    }

    String uId = '';
    String uName = '';
    if (json['user'] is Map) {
      uId = json['user']['_id']?.toString() ?? json['user']['id']?.toString() ?? '';
      uName = json['user']['name']?.toString() ?? json['user']['Name']?.toString() ?? '';
    } else {
      uId = json['userId']?.toString() ?? json['user']?.toString() ?? '';
    }
    if (uName.isEmpty && json['userName'] != null) {
      uName = json['userName'].toString();
    }
    if (uName.isEmpty) {
      uName = 'User';
    }

    // The backend stores bookingDate as "YYYY-MM-DD" and startTime/endTime as "HH:mm".
    // Combine them into proper DateTime objects.
    final bookingDate = json['bookingDate']?.toString() ?? '';
    final rawStart = json['startTime']?.toString() ?? '';
    final rawEnd = json['endTime']?.toString() ?? '';

    DateTime parsedStart;
    DateTime parsedEnd;

    if (bookingDate.isNotEmpty && rawStart.contains(':') && rawEnd.contains(':')) {
      // Backend format: bookingDate="2026-04-12", startTime="10:00", endTime="12:00"
      parsedStart = DateTime.tryParse('${bookingDate}T$rawStart:00') ?? DateTime.now();
      parsedEnd = DateTime.tryParse('${bookingDate}T$rawEnd:00') ?? DateTime.now();
    } else {
      // Fallback: try parsing as full ISO strings
      parsedStart = DateTime.tryParse(rawStart)?.toLocal() ?? DateTime.now();
      parsedEnd = DateTime.tryParse(rawEnd)?.toLocal() ?? DateTime.now();
    }

    final booking = RoomBooking(
      id: (json['_id'] ?? json['id'])?.toString() ?? '',
      roomId: rId,
      roomName: rName,
      userId: uId,
      userName: uName,
      startTime: parsedStart,
      endTime: parsedEnd,
      status: json['status']?.toString() ?? 'active',
    );

    print("✅ PARSED BOOKING: id=${booking.id}, room=${booking.roomName}, roomId=${booking.roomId}");
    return booking;
  }
}

/// Manages study-room booking state and related notifications.
class RoomProvider extends ChangeNotifier {
  final NotificationService _notifications = NotificationService();

  List<RoomBooking> _bookings = [];
  List<Room> _rooms = [];
  bool _isLoading = false;
  String? _error;

  /// Persistent cache: roomId → room name.
  /// Populated from fetchRooms() and every successful bookRoom() call,
  /// so that fetchMyBookings() can resolve names even when the API
  /// only returns a plain roomId string.
  final Map<String, String> _roomNameCache = {};

  bool _roomsLoaded = false;

  List<RoomBooking> get bookings => List.unmodifiable(_bookings);
  List<Room> get rooms => List.unmodifiable(_rooms);
  bool get isLoading => _isLoading;
  String? get error => _error;

  // --- Notification ID helpers ---
  int _confirmId(String bookingId) => bookingId.hashCode & 0x7FFFFFFF;
  int _reminderId(String bookingId) => (_confirmId(bookingId) + 1) & 0x7FFFFFFF;
  int _cancelId(String bookingId) => (_confirmId(bookingId) + 2) & 0x7FFFFFFF;

  /// Fetch all rooms from the API and cache their names for booking resolution.
  Future<void> fetchRooms() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await ApiService.getRooms();
      _rooms = data.map((json) => Room.fromJson(json)).toList();
      _roomsLoaded = true;

      // Populate the room-name cache from API rooms
      for (final room in _rooms) {
        _roomNameCache[room.id] = room.name;
        print("🗺️ Cached API room: ${room.id} → ${room.name}");
      }

      print("✅ Loaded ${_rooms.length} rooms from API");
    } catch (e) {
      print("❌ fetchRooms error: $e");
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Resolve a roomId to a human-readable room name.
  /// Checks the persistent cache first, then falls back to the _rooms list.
  String _resolveRoomName(String roomId) {
    // 1. Check the persistent cache (includes API rooms + previous bookings)
    if (_roomNameCache.containsKey(roomId)) {
      print("🗺️ Cache HIT for roomId=$roomId → ${_roomNameCache[roomId]}");
      return _roomNameCache[roomId]!;
    }

    // 2. Fall back to the loaded _rooms list
    final match = _rooms.cast<Room?>().firstWhere(
      (r) => r?.id == roomId,
      orElse: () => null,
    );
    if (match != null) {
      _roomNameCache[roomId] = match.name; // cache for next time
      print("🗺️ Rooms-list match for roomId=$roomId → ${match.name}");
      return match.name;
    }

    print("⚠️ No room name found for roomId=$roomId");
    return roomId.isNotEmpty ? 'Room $roomId' : 'Unknown Room';
  }

  /// Load current user's bookings from backend.
  /// If rooms haven't been loaded yet, fetches them first so names resolve correctly.
  Future<void> fetchMyBookings() async {
    // Ensure rooms cache is populated before resolving booking room names
    if (!_roomsLoaded) {
      await fetchRooms();
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await ApiService.getMyBookings();
      print("📥 RAW BOOKINGS DATA: $data");
      _bookings = data.map((json) => RoomBooking.fromJson(json)).toList();

      // Cross-reference with cache / local rooms to fill in proper room names
      for (int i = 0; i < _bookings.length; i++) {
        final b = _bookings[i];
        print("🔍 Booking ${b.id}: roomId=${b.roomId}, current roomName=${b.roomName}");

        if (b.roomName.startsWith('Room ') || b.roomName == 'Unknown Room') {
          final resolvedName = _resolveRoomName(b.roomId);
          if (resolvedName != b.roomName) {
            _bookings[i] = RoomBooking(
              id: b.id,
              roomId: b.roomId,
              roomName: resolvedName,
              userId: b.userId,
              userName: b.userName,
              startTime: b.startTime,
              endTime: b.endTime,
              status: b.status,
            );
            print("🔄 Updated room name for booking ${b.id}: $resolvedName");
          }
        }
      }

      print("✅ Loaded ${_bookings.length} reservations");
      for (final b in _bookings) {
        print("   📌 ${b.id} -> roomId=${b.roomId}, roomName=${b.roomName} (${b.startTime} - ${b.endTime})");
      }
    } catch (e) {
      print("❌ fetchMyBookings error: $e");
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Book a room: calls API, refetches list, sets notifications
  Future<bool> bookRoom({
    required String roomId,
    required String roomName,
    required String userId,
    required String userName,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      // Cache the room name BEFORE the API call so that fetchMyBookings()
      // can resolve it even if the API only returns a roomId string.
      _roomNameCache[roomId] = roomName;
      print("🗺️ Cached room name before booking: $roomId → $roomName");

      await ApiService.bookRoom(
        roomId: roomId,
        startTime: startTime.toIso8601String(),   // keep local — no UTC shift
        endTime: endTime.toIso8601String(),
      );

      print("✅ Booking API call succeeded — now refreshing bookings list…");

      // Refresh list from API so the new booking appears immediately
      await fetchMyBookings();

      // Explicit notify to guarantee UI rebuilds after the fetch
      print("📊 Bookings count after refresh: ${_bookings.length}");
      for (final b in _bookings) {
        print("   📌 ${b.id} → room=${b.roomName} (${b.startTime} – ${b.endTime})");
      }
      notifyListeners();

      // --- Notifications (best-effort, must not break booking flow) ---
      try {
        final booking = _bookings.cast<RoomBooking?>().firstWhere(
          (b) => b?.roomId == roomId &&
                 (b?.startTime.isAtSameMomentAs(startTime) ?? false),
          orElse: () => null,
        );

        if (booking != null) {
          print("📌 New booking found: id=${booking.id}, roomName=${booking.roomName}");

          // 1. Instant confirmation
          await _notifications.showNotification(
            id: _confirmId(booking.id),
            title: 'Room Booked ✅',
            body: '$roomName reserved from ${_formatTime(startTime)} to ${_formatTime(endTime)}.',
          );

          // 2. Scheduled 30-min reminder
          final reminderTime = startTime.subtract(const Duration(minutes: 30));
          if (reminderTime.isAfter(DateTime.now())) {
            await _notifications.scheduleNotification(
              id: _reminderId(booking.id),
              title: 'Room Booking Reminder ⏰',
              body: 'Your $roomName session starts in 30 minutes.',
              scheduledTime: reminderTime,
            );
          }
        } else {
          print("⚠️ Could not find newly created booking in list after refresh");
        }
      } catch (notifError) {
        // Notification failure must NOT prevent a successful booking result
        print("⚠️ Notification error (booking still succeeded): $notifError");
      }

      return true;
    } catch (e) {
      print("❌ bookRoom error: $e");
      rethrow;
    }
  }

  /// Cancel a booking: calls API, refetches list, cancels notifications
  Future<bool> cancelBooking(String bookingId) async {
    try {
      await ApiService.cancelBooking(bookingId);
      await fetchMyBookings();

      // Cancel the 30-min reminder
      await _notifications.cancelNotification(_reminderId(bookingId));

      // Cancellation confirmation
      await _notifications.showNotification(
        id: _cancelId(bookingId),
        title: 'Booking Cancelled ❌',
        body: 'Your reservation has been cancelled.',
      );

      return true;
    } catch (e) {
      print("❌ cancelBooking error: $e");
      rethrow;
    }
  }

  List<RoomBooking> getUserBookings(String userId) {
    // API only returns my bookings anyway, so we just return _bookings
    return List.unmodifiable(_bookings);
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}
