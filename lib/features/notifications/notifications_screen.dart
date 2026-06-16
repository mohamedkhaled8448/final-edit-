import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/api/api_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final data = await ApiService.getNotifications();
      if (mounted) {
        setState(() {
          _notifications = data;
          _isLoading = false;
        });
      }
      // Mark all as read
      await ApiService.markNotificationsRead();
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _notifications.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.55,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary.withOpacity(0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.notifications_none_rounded,
                                      size: 48,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  Text(
                                    'No notifications',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.onSurface.withOpacity(0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      itemCount: _notifications.length,
                      itemBuilder: (context, index) {
                        final n = _notifications[index];
                        final message = n['message']?.toString() ?? '';
                        final isRead = n['isRead'] == true;
                        final createdAt = DateTime.tryParse(n['createdAt']?.toString() ?? '');
                        final timeStr = createdAt != null
                            ? _formatTime(createdAt)
                            : '';

                        // Determine icon dynamically
                        IconData leadingIcon = Icons.notifications_rounded;
                        Color iconColor = colorScheme.primary;
                        if (message.contains('✅') || message.toLowerCase().contains('approved') || message.toLowerCase().contains('returned')) {
                          leadingIcon = Icons.check_circle_rounded;
                          iconColor = const Color(0xFF10B981); // Green
                        } else if (message.contains('❌') || message.toLowerCase().contains('rejected') || message.toLowerCase().contains('cancelled')) {
                          leadingIcon = Icons.cancel_rounded;
                          iconColor = const Color(0xFFEF4444); // Red
                        } else if (message.contains('📅') || message.contains('Due') || message.toLowerCase().contains('booking')) {
                          leadingIcon = Icons.calendar_today_rounded;
                          iconColor = Colors.amber.shade700;
                        }

                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: isRead 
                                ? (isDark ? const Color(0xFF151B2C) : Colors.white)
                                : (isDark ? const Color(0xFF1E2640) : colorScheme.primary.withOpacity(0.06)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isRead 
                                  ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                                  : colorScheme.primary.withOpacity(isDark ? 0.25 : 0.15),
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isRead 
                                    ? colorScheme.onSurface.withOpacity(0.06) 
                                    : iconColor.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                leadingIcon,
                                color: isRead 
                                    ? colorScheme.onSurface.withOpacity(0.4) 
                                    : iconColor,
                                size: 22,
                              ),
                            ),
                            title: Text(
                              message, 
                              style: TextStyle(
                                fontWeight: isRead ? FontWeight.w500 : FontWeight.bold,
                                fontSize: 13.5,
                                color: isRead ? colorScheme.onSurface.withOpacity(0.8) : colorScheme.onSurface,
                              ),
                            ),
                            subtitle: timeStr.isNotEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      timeStr, 
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: colorScheme.onSurface.withOpacity(0.4),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  String _formatTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM d, yyyy').format(date);
  }
}
