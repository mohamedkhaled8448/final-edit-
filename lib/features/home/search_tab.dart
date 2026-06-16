import 'package:flutter/material.dart';
import '../../models/book.dart';
import '../../widgets/book_details_sheet.dart';
import '../../widgets/mobile_book_card.dart';

class SearchTab extends StatefulWidget {
  final List<Book> books;
  final Set<String> checkedOutBookIds;
  final Set<String> favoriteBookIds;
  final Function(Book) onCheckout;

  /// Async callback so the book card / details sheet can show a loading state.
  final Future<void> Function(String bookId) onToggleFavorite;
  final Future<void> Function() onRefresh;

  const SearchTab({
    super.key,
    required this.books,
    required this.checkedOutBookIds,
    required this.favoriteBookIds,
    required this.onCheckout,
    required this.onToggleFavorite,
    required this.onRefresh,
  });

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  String _searchQuery = '';
  String _selectedCategory = 'All';

  List<String> get _categories {
    final cats = widget.books.map((b) => b.category).toSet().toList()..sort();
    return ['All', ...cats];
  }

  List<Book> get _filteredBooks {
    return widget.books.where((book) {
      final q = _searchQuery.toLowerCase();
      final matchesSearch = _searchQuery.isEmpty ||
          book.title.toLowerCase().contains(q) ||
          book.author.toLowerCase().contains(q) ||
          book.isbn.contains(_searchQuery);

      final matchesCategory =
          _selectedCategory == 'All' || book.category == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  void _showBookDetails(Book book) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookDetailsSheet(
        book: book,
        isCheckedOut: widget.checkedOutBookIds.contains(book.id),
        isFavorite: widget.favoriteBookIds.contains(book.id),
        onCheckout: () {
          Navigator.pop(context);
          widget.onCheckout(book);
        },
        onToggleFavorite: () => widget.onToggleFavorite(book.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredBooks;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Search Books',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
        actions: [
          IconButton(
            onPressed: widget.onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Container(
            color: Colors.transparent,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search books, authors, ISBN...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20, color: colorScheme.primary.withOpacity(0.7)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 20),
                            onPressed: () => setState(() => _searchQuery = ''),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          
          // Horizontal scrolling row of categories (Pills style)
          SizedBox(
            height: 38,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final category = _categories[index];
                final isSelected = category == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedCategory = category);
                      }
                    },
                    backgroundColor: isDark ? const Color(0xFF1E2640) : const Color(0xFFF1F5F9),
                    selectedColor: colorScheme.primary,
                    labelStyle: TextStyle(
                      color: isSelected 
                          ? Colors.white 
                          : colorScheme.onSurface.withOpacity(0.7),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSelected 
                            ? Colors.transparent 
                            : (isDark ? const Color(0xFF2E3856) : const Color(0xFFE2E8F0)),
                        width: 0.8,
                      ),
                    ),
                    showCheckmark: false,
                  ),
                );
              },
            ),
          ),
          
          const SizedBox(height: 12),
          
          // Results count
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Results',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface.withOpacity(0.55),
                  ),
                ),
                Text(
                  '${filtered.length} books found',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 8),
          
          // Book Cards List
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: filtered.isEmpty
                  ? ListView(
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.45,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: colorScheme.error.withOpacity(0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.search_off_rounded,
                                      size: 44,
                                      color: colorScheme.error,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  const Text(
                                    'No books found',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Try adjusting your search keywords or filter to find matches.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colorScheme.onSurface.withOpacity(0.5),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  TextButton.icon(
                                    onPressed: () => setState(() {
                                      _searchQuery = '';
                                      _selectedCategory = 'All';
                                    }),
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text('Reset filters', style: TextStyle(fontWeight: FontWeight.bold)),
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
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final book = filtered[index];
                        return MobileBookCard(
                          book: book,
                          isCheckedOut: widget.checkedOutBookIds.contains(book.id),
                          isFavorite: widget.favoriteBookIds.contains(book.id),
                          onTap: () => _showBookDetails(book),
                          onToggleFavorite: () => widget.onToggleFavorite(book.id),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
