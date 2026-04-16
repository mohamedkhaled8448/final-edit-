import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MyBooksTab extends StatelessWidget {
  final List<Map<String, dynamic>> borrows;
  final Function(String) onReturn;
  final Future<void> Function() onRefresh;

  const MyBooksTab({
    super.key,
    required this.borrows,
    required this.onReturn,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Filter to show only active borrows (pending, borrowed, overdue)
    final activeBorrows = borrows.where((b) {
      final status = b['status']?.toString() ?? '';
      return status == 'pending' || status == 'borrowed' || status == 'overdue';
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Books'),
        actions: [
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: activeBorrows.isEmpty
            ? ListView(
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.6,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.book_outlined, size: 80,
                              color: colorScheme.onSurface.withValues(alpha: 0.3)),
                          const SizedBox(height: 16),
                          const Text('No books checked out',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text(
                            'Start exploring our catalog to find\nyour next great read!',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.6)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('My Books',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          '${activeBorrows.length} book${activeBorrows.length != 1 ? 's' : ''}',
                          style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  ),
                  ...activeBorrows.map((borrow) => _BorrowCard(
                        borrow: borrow,
                        onReturn: onReturn,
                      )),
                ],
              ),
      ),
    );
  }
}

class _BorrowCard extends StatelessWidget {
  final Map<String, dynamic> borrow;
  final Function(String) onReturn;

  const _BorrowCard({required this.borrow, required this.onReturn});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final status = borrow['status']?.toString() ?? 'pending';
    final book = borrow['book'] is Map ? borrow['book'] as Map<String, dynamic> : <String, dynamic>{};
    final bookId = (book['_id'] ?? book['id'] ?? borrow['book'])?.toString() ?? '';
    final title = book['title']?.toString() ?? 'Unknown Book';
    final author = book['author']?.toString() ?? '';
    final category = book['category']?.toString() ?? '';

    final borrowDate = DateTime.tryParse(borrow['borrowDate']?.toString() ?? '');
    final dueDate = DateTime.tryParse(borrow['dueDate']?.toString() ?? '');
    final df = DateFormat('MMM d, yyyy');

    // Status badge
    final Color statusBg;
    final Color statusFg;
    final String statusLabel;
    switch (status) {
      case 'pending':
        statusBg = Colors.orange.shade100;
        statusFg = Colors.orange.shade800;
        statusLabel = 'Pending Approval';
      case 'borrowed':
        statusBg = Colors.green.shade100;
        statusFg = Colors.green.shade800;
        statusLabel = 'With You';
      case 'overdue':
        statusBg = Colors.red.shade100;
        statusFg = Colors.red.shade800;
        statusLabel = 'Overdue';
      default:
        statusBg = Colors.grey.shade100;
        statusFg = Colors.grey.shade800;
        statusLabel = status;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (author.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(author, style: TextStyle(color: Colors.grey.shade600),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                      if (category.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(category, style: const TextStyle(fontSize: 12),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(statusLabel,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: statusFg)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (borrowDate != null)
                          Text('From: ${df.format(borrowDate)}',
                              style: TextStyle(color: colorScheme.onPrimaryContainer, fontWeight: FontWeight.w600)),
                        if (dueDate != null)
                          Text('Due: ${df.format(dueDate)}',
                              style: TextStyle(color: colorScheme.onPrimaryContainer, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (status == 'borrowed' || status == 'overdue') ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => onReturn(bookId),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colorScheme.error),
                    foregroundColor: colorScheme.error,
                  ),
                  child: const Text('Return Book'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
