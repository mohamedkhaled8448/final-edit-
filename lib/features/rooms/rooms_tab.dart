import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/room.dart';
import '../../providers/room_provider.dart';
import '../../providers/user_provider.dart';
import '../../widgets/room_card.dart';
import '../../widgets/reservation_card.dart';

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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study Rooms'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Available Rooms'),
            Tab(text: 'My Reservations'),
          ],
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
        // Show spinner while loading
        if (provider.isLoading && provider.rooms.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Show error with retry if load failed
        if (provider.error != null && provider.rooms.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load rooms',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  provider.error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => provider.fetchRooms(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        final rooms = provider.rooms;

        if (rooms.isEmpty) {
          return const Center(child: Text('No rooms available at the moment.'));
        }

        return RefreshIndicator(
          onRefresh: () => provider.fetchRooms(),
          child: ListView.builder(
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
                  Icons.event_busy,
                  size: 64,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  'No reservations',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => roomProvider.fetchMyBookings(), 
                  icon: const Icon(Icons.refresh), 
                  label: const Text('Refresh'),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => roomProvider.fetchMyBookings(),
          child: ListView.builder(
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
    return Padding(
      padding: EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        top: 24.0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24.0,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Reserve ${widget.room.name}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 24),
          ListTile(
            title: const Text('Date'),
            subtitle: Text(_selectedDate == null 
              ? 'Select a date' 
              : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}'),
            trailing: const Icon(Icons.calendar_today),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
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
          const SizedBox(height: 8),
          ListTile(
            title: const Text('Start Time'),
            subtitle: Text(_startTime == null ? 'Select start time' : _startTime!.format(context)),
            trailing: const Icon(Icons.access_time),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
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
          const SizedBox(height: 8),
          ListTile(
            title: const Text('End Time'),
            subtitle: Text(_endTime == null ? 'Select end time' : _endTime!.format(context)),
            trailing: const Icon(Icons.access_time),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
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
          ElevatedButton(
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
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: const Text('Confirm Booking'),
          ),
        ],
      ),
    );
  }
}
