import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/room.dart';
import '../../providers/room_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/room_card.dart';
import '../../widgets/reservation_card.dart';
import '../../core/locale/app_strings.dart';

class RoomsTab extends StatefulWidget {
  const RoomsTab({super.key});

  @override
  State<RoomsTab> createState() => _RoomsTabState();
}

class _RoomsTabState extends State<RoomsTab> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Fetch rooms and bookings from backend on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<RoomProvider>(context, listen: false);
      provider.fetchRooms();
      provider.fetchMyBookings();
    });

    // Re-fetch data every time the user switches tabs
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      final provider = Provider.of<RoomProvider>(context, listen: false);
      if (_tabController.index == 0) {
        print("📂 Available Rooms tab selected – refreshing rooms");
        provider.fetchRooms();
      } else if (_tabController.index == 1) {
        print("📂 My Reservations tab selected – refreshing bookings");
        provider.fetchMyBookings();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleReserve(BuildContext context, Room room) {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final user = userProvider.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to reserve a room')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        return _ReservationPickerSheet(
          room: room,
        );
      },
    );
  }

  void _handleCancel(BuildContext context, String bookingId) async {
    final roomProvider = Provider.of<RoomProvider>(context, listen: false);
    
    try {
      await roomProvider.cancelBooking(bookingId);
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reservation cancelled successfully.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to cancel reservation.'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          S.of(context).studyRooms,
          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF151B2C) : const Color(0xFFEEF2F6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: colorScheme.primary,
              ),
              labelColor: Colors.white,
              unselectedLabelColor: colorScheme.onSurface.withOpacity(0.6),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              tabs: [
                Tab(text: S.of(context).availableRooms),
                Tab(text: S.of(context).myReservations),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildRoomsList(),
          _buildReservationsList(),
        ],
      ),
    );
  }

  Widget _buildRoomsList() {
    return Consumer<RoomProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && provider.rooms.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.error != null && provider.rooms.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  S.of(context).failedLoadRooms,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  provider.error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => provider.fetchRooms(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(S.of(context).retry),
                ),
              ],
            ),
          );
        }

        final rooms = provider.rooms;

        if (rooms.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.meeting_room_outlined, size: 64, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
                const SizedBox(height: 16),
                Text(
                  S.of(context).noRooms,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => provider.fetchRooms(),
          child: ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: rooms.length,
            itemBuilder: (context, index) {
              final room = rooms[index];
              return RoomCard(
                room: room,
                onReserve: () => _handleReserve(context, room),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildReservationsList() {
    return Consumer2<RoomProvider, UserProvider>(
      builder: (context, roomProvider, userProvider, child) {
        final user = userProvider.currentUser;
        if (user == null) {
          return const Center(child: Text('Please log in to view reservations.'));
        }

        if (roomProvider.isLoading && roomProvider.bookings.isEmpty) {
             return const Center(child: CircularProgressIndicator());
        }

        if (roomProvider.error != null && roomProvider.bookings.isEmpty) {
            return Center(child: Text('Failed to load reservations: ${roomProvider.error}'));
        }

        final userBookings = roomProvider.getUserBookings(user.id);

        if (userBookings.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.event_busy_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  S.of(context).noReservations,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => roomProvider.fetchMyBookings(), 
                  icon: const Icon(Icons.refresh_rounded), 
                  label: Text(S.of(context).refresh),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => roomProvider.fetchMyBookings(),
          child: ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: userBookings.length,
            itemBuilder: (context, index) {
              final booking = userBookings[index];
              return ReservationCard(
                booking: booking,
                onCancel: () => _handleCancel(context, booking.id),
              );
            },
          ),
        );
      },
    );
  }
}

class _ReservationPickerSheet extends StatefulWidget {
  final Room room;

  const _ReservationPickerSheet({required this.room});

  @override
  State<_ReservationPickerSheet> createState() => _ReservationPickerSheetState();
}

class _ReservationPickerSheetState extends State<_ReservationPickerSheet> {
  DateTime? _selectedDate;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 12.0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withOpacity(0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            S.of(context).reserveRoom(widget.room.name),
            style: TextStyle(
              fontSize: 18, 
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
              letterSpacing: -0.5,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 20),
          ListTile(
            title: Text(
              S.of(context).date,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: colorScheme.onSurface.withOpacity(0.5)),
            ),
            subtitle: Text(
              _selectedDate == null 
                ? S.of(context).selectDate
                : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: colorScheme.onSurface),
            ),
            trailing: Icon(Icons.calendar_today_rounded, size: 18, color: colorScheme.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: isDark ? const Color(0xFF2E3856) : const Color(0xFFE2E8F0)),
            ),
            tileColor: isDark ? const Color(0xFF1E2640) : const Color(0xFFF8FAFC),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (date != null) {
                setState(() => _selectedDate = date);
              }
            },
          ),
          const SizedBox(height: 12),
          ListTile(
            title: Text(
              S.of(context).startTime,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: colorScheme.onSurface.withOpacity(0.5)),
            ),
            subtitle: Text(
              _startTime == null ? S.of(context).selectStartTime : _startTime!.format(context),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: colorScheme.onSurface),
            ),
            trailing: Icon(Icons.access_time_rounded, size: 18, color: colorScheme.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: isDark ? const Color(0xFF2E3856) : const Color(0xFFE2E8F0)),
            ),
            tileColor: isDark ? const Color(0xFF1E2640) : const Color(0xFFF8FAFC),
            onTap: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.now(),
              );
              if (time != null) {
                setState(() => _startTime = time);
              }
            },
          ),
          const SizedBox(height: 12),
          ListTile(
            title: Text(
              S.of(context).endTime,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: colorScheme.onSurface.withOpacity(0.5)),
            ),
            subtitle: Text(
              _endTime == null ? S.of(context).selectEndTime : _endTime!.format(context),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: colorScheme.onSurface),
            ),
            trailing: Icon(Icons.access_time_rounded, size: 18, color: colorScheme.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: isDark ? const Color(0xFF2E3856) : const Color(0xFFE2E8F0)),
            ),
            tileColor: isDark ? const Color(0xFF1E2640) : const Color(0xFFF8FAFC),
            onTap: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _startTime ?? TimeOfDay.now(),
              );
              if (time != null) {
                setState(() => _endTime = time);
              }
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: (_selectedDate != null && _startTime != null && _endTime != null)
                  ? () async {
                      try {
                        final startDateTime = DateTime(
                          _selectedDate!.year,
                          _selectedDate!.month,
                          _selectedDate!.day,
                          _startTime!.hour,
                          _startTime!.minute,
                        );
                        final endDateTime = DateTime(
                          _selectedDate!.year,
                          _selectedDate!.month,
                          _selectedDate!.day,
                          _endTime!.hour,
                          _endTime!.minute,
                        );
  
                        final userProvider = Provider.of<UserProvider>(context, listen: false);
                        final user = userProvider.currentUser;
                        if (user == null) return;
  
                        await Provider.of<RoomProvider>(context, listen: false).bookRoom(
                          roomId: widget.room.id,
                          roomName: widget.room.name,
                          userId: user.id,
                          userName: user.firstName,
                          startTime: startDateTime,
                          endTime: endDateTime,
                        );
  
                        if (context.mounted) {
                          Navigator.pop(context); // Close sheet
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${widget.room.name} has been reserved!'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Failed to reserve room. Please try again.'),
                              backgroundColor: Theme.of(context).colorScheme.error,
                            ),
                          );
                        }
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(S.of(context).confirmBooking, style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
