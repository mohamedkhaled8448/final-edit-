// lib/features/home/main_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_service.dart';
import '../../models/book.dart';
import '../../providers/user_provider.dart';
import '../../providers/book_provider.dart';
import '../../services/favorite_service.dart';
import '../../services/notification_service.dart';
import '../../core/locale/app_strings.dart';
import '../chat/chat_screen.dart';
import '../notifications/notifications_screen.dart';
import 'home_tab.dart';
import 'search_tab.dart';
import 'my_books_tab.dart';
import '../profile/profile_tab.dart';
import '../rooms/rooms_tab.dart';
import '../../providers/room_provider.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  List<Book> _books = [];
  bool _isLoading = true;
  String? _loadError;

  final Set<String> _checkedOutBookIds = {};
  final Set<String> _favoriteBookIds = {};

  /// Books whose favorite toggle is currently being processed.
  final Set<String> _processingFavoriteIds = {};

  List<Map<String, dynamic>> _borrows = [];
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _loadBooks();
    _loadUserData();
    _loadBorrows();
    _loadNotificationCount();

    // Fetch rooms from API
    Future.microtask(() {
      if (mounted) {
        context.read<RoomProvider>().fetchRooms();
      }
    });
  }

  Future<void> _loadBorrows() async {
    try {
      final borrows = await ApiService.getMyBorrows();
      if (mounted) {
        setState(() {
          _borrows = borrows;
          // Update checked out IDs from active borrows
          _checkedOutBookIds.clear();
          for (final b in borrows) {
            final status = b['status']?.toString() ?? '';
            if (status == 'pending' || status == 'borrowed') {
              final bookId = (b['book'] is Map ? b['book']['_id'] : b['book'])?.toString() ?? '';
              if (bookId.isNotEmpty) _checkedOutBookIds.add(bookId);
            }
          }
        });
      }
    } catch (e) {
      print("⚠️ Failed to load borrows: $e");
    }
  }

  Future<void> _loadUserData() async {
    try {
      final data = await ApiService.getMe();
      if (mounted && data.isNotEmpty) {
        final favorites = data['favorites'] as List<dynamic>? ?? [];
        final borrowed = data['booksBorrowed'] as List<dynamic>? ?? [];
        setState(() {
          _favoriteBookIds.clear();
          _favoriteBookIds.addAll(favorites.map((e) => e.toString()));
          _checkedOutBookIds.clear();
          _checkedOutBookIds.addAll(borrowed.map((e) => e.toString()));
        });
      }
    } catch (e) {
      print("⚠️ Failed to load user data: $e");
    }
  }

  Future<void> _loadNotificationCount() async {
    try {
      final notifications = await ApiService.getNotifications();
      if (mounted) {
        setState(() {
          _unreadNotifications = notifications.where((n) => n['isRead'] != true).length;
        });
      }
    } catch (e) {
      print("⚠️ Failed to load notifications: $e");
    }
  }

  Future<void> _loadBooks() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final books = await ApiService.getBooks();
      if (mounted) {
        setState(() {
          _books = books;
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.message;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = 'Failed to load books. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  List<Book> get _checkedOutBooks =>
      _books.where((book) => _checkedOutBookIds.contains(book.id)).toList();

  Future<void> _checkoutBook(Book book) async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    if (userProvider.currentUser == null) return;

    if (_checkedOutBookIds.contains(book.id)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('You already have a pending or active request for this book'),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // Show date picker sheet
    final dates = await showModalBottomSheet<Map<String, DateTime>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _BorrowDatePicker(bookTitle: book.title),
    );
    if (dates == null) return;

    final bookProvider = context.read<BookProvider>();
    try {
      await ApiService.checkoutBook(
        userProvider.currentUser!.id,
        book.id,
        borrowDate: dates['from']!,
        dueDate: dates['to']!,
      );
      await _loadUserData();
      await _loadBorrows();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Borrow request for "${book.title}" submitted — pending approval'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _returnBook(String bookId) async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    if (userProvider.currentUser == null) return;

    final book = _books.firstWhere((b) => b.id == bookId);
    final bookProvider = context.read<BookProvider>();
    try {
      await ApiService.returnBook(userProvider.currentUser!.id, bookId);
      setState(() {
        book.availableCopies++;
        _checkedOutBookIds.remove(bookId);
      });
      await bookProvider.onBookReturned(book);
      await _loadUserData();
      await _loadBorrows();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Returned "${book.title}"'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _toggleFavorite(String bookId) async {
    // Prevent duplicate concurrent actions on the same book.
    if (_processingFavoriteIds.contains(bookId)) return;

    final wasFavorite = _favoriteBookIds.contains(bookId);

    // 1. Mark as processing & update UI instantly (optimistic update).
    setState(() {
      _processingFavoriteIds.add(bookId);
      if (wasFavorite) {
        _favoriteBookIds.remove(bookId);
      } else {
        _favoriteBookIds.add(bookId);
      }
    });

    try {
      if (wasFavorite) {
        await FavoriteService.removeFavorite(
          bookId: bookId,
          favoriteIds: _favoriteBookIds,
        );
      } else {
        await FavoriteService.addFavorite(
          bookId: bookId,
          favoriteIds: _favoriteBookIds,
        );
      }

      if (mounted) {
        final message = wasFavorite ? 'Removed from favorites' : 'Added to favorites';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    wasFavorite ? Icons.star_border : Icons.star,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(message),
                ],
              ),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
      }
    } catch (e) {
      // Rollback optimistic update on failure.
      if (mounted) {
        setState(() {
          if (wasFavorite) {
            _favoriteBookIds.add(bookId);
          } else {
            _favoriteBookIds.remove(bookId);
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not update favorites. Please try again.'),
            backgroundColor: Theme.of(context).colorScheme.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingFavoriteIds.remove(bookId));
      }
    }
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_off_rounded,
                size: 64,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.4)),
            const SizedBox(height: 16),
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loadBooks,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final userProvider = Provider.of<UserProvider>(context);
    if (userProvider.currentUser == null) {
      return const Center(child: Text('User not logged in'));
    }

    final screens = [
      HomeTab(
        books: _books,
        user: userProvider.currentUser!,
        checkedOutBookIds: _checkedOutBookIds,
        favoriteBookIds: _favoriteBookIds,
        onCheckout: _checkoutBook,
        onToggleFavorite: _toggleFavorite,
        onRefresh: _loadBooks,
        onProfileTap: () => setState(() => _currentIndex = 4),
        unreadNotifications: _unreadNotifications,
        onNotificationsTap: () async {
          await Navigator.push(context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()));
          _loadNotificationCount();
        },
      ),
      SearchTab(
        books: _books,
        checkedOutBookIds: _checkedOutBookIds,
        favoriteBookIds: _favoriteBookIds,
        onCheckout: _checkoutBook,
        onToggleFavorite: _toggleFavorite,
        onRefresh: _loadBooks,
      ),
      MyBooksTab(
        borrows: _borrows,
        onReturn: _returnBook,
        onRefresh: () async { await _loadBooks(); await _loadBorrows(); },
      ),
      const RoomsTab(),
      ProfileTab(
        user: userProvider.currentUser!,
        checkedOutCount: _checkedOutBookIds.length,
        favoriteCount: _favoriteBookIds.length,
        onRefresh: _loadBooks,
      ),
    ];

    return IndexedStack(
      index: _currentIndex,
      children: screens,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildBody(),
      floatingActionButton: (_isLoading || _loadError != null)
          ? null
          : FloatingActionButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ChatScreen())),
              tooltip: 'Library Assistant',
              child: const Icon(Icons.smart_toy),
            ),
      bottomNavigationBar: (_isLoading || _loadError != null)
          ? null
          : BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              type: BottomNavigationBarType.fixed,
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.home_outlined),
                  activeIcon: const Icon(Icons.home),
                  label: S.of(context).home,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.search),
                  label: S.of(context).search,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.book_outlined),
                  activeIcon: const Icon(Icons.book),
                  label: S.of(context).myBooks,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.meeting_room_outlined),
                  activeIcon: const Icon(Icons.meeting_room),
                  label: S.of(context).rooms,
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.person_outline),
                  activeIcon: const Icon(Icons.person),
                  label: S.of(context).profile,
                ),
              ],
            ),
    );
  }
}

class _BorrowDatePicker extends StatefulWidget {
  final String bookTitle;
  const _BorrowDatePicker({required this.bookTitle});

  @override
  State<_BorrowDatePicker> createState() => _BorrowDatePickerState();
}

class _BorrowDatePickerState extends State<_BorrowDatePicker> {
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now().add(const Duration(days: 14));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Borrow "${widget.bookTitle}"',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 24),
          ListTile(
            title: const Text('From'),
            subtitle: Text(DateFormat('MMM d, yyyy').format(_fromDate)),
            trailing: const Icon(Icons.calendar_today),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: _fromDate,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (date != null) setState(() => _fromDate = date);
            },
          ),
          const SizedBox(height: 8),
          ListTile(
            title: const Text('Return by'),
            subtitle: Text(DateFormat('MMM d, yyyy').format(_toDate)),
            trailing: const Icon(Icons.calendar_today),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                initialDate: _toDate,
                firstDate: _fromDate.add(const Duration(days: 1)),
                lastDate: _fromDate.add(const Duration(days: 60)),
              );
              if (date != null) setState(() => _toDate = date);
            },
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, {'from': _fromDate, 'to': _toDate}),
            style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
            child: const Text('Submit Borrow Request'),
          ),
        ],
      ),
    );
  }
}
