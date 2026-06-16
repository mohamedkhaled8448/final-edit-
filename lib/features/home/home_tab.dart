import 'package:flutter/material.dart';
import '../../models/book.dart';
import '../../models/user.dart';
import '../../widgets/book_details_sheet.dart';
import '../../widgets/mobile_book_card.dart';
import '../../widgets/entity_image.dart';

class HomeTab extends StatelessWidget {
  final List<Book> books;
  final User user;
  final Set<String> checkedOutBookIds;
  final Set<String> favoriteBookIds;
  final Function(Book) onCheckout;
  final Future<void> Function(String) onToggleFavorite;
  final Future<void> Function() onRefresh;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;
  final int unreadNotifications;

  const HomeTab({
    super.key,
    required this.books,
    required this.user,
    required this.checkedOutBookIds,
    required this.favoriteBookIds,
    required this.onCheckout,
    required this.onToggleFavorite,
    required this.onRefresh,
    this.onProfileTap,
    this.onNotificationsTap,
    this.unreadNotifications = 0,
  });

  void _showBookDetails(BuildContext context, Book book) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookDetailsSheet(
        book: book,
        isCheckedOut: checkedOutBookIds.contains(book.id),
        isFavorite: favoriteBookIds.contains(book.id),
        onCheckout: () {
          Navigator.pop(context);
          onCheckout(book);
        },
        onToggleFavorite: () => onToggleFavorite(book.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (books.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: const CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.library_books_rounded, size: 48, color: Colors.grey),
                        SizedBox(height: 12),
                        Text('No books available.', style: TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final usedIds = <String>{};

    // --- 1. Top Rated ---
    final topRated = books
        .where((b) => b.rating > 0 && !usedIds.contains(b.id))
        .toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));
    final topRatedList = topRated.take(6).toList();
    usedIds.addAll(topRatedList.map((b) => b.id));

    // --- 2. Popular Now ---
    final popular = books
        .where((b) =>
            b.availableCopies > 0 &&
            b.availableCopies < b.totalCopies &&
            !usedIds.contains(b.id))
        .toList();
    popular.shuffle();
    final popularList = popular.take(6).toList();
    usedIds.addAll(popularList.map((b) => b.id));

    // --- 3. Recommended for You ---
    print('');
    print('╔══════════════════════════════════════════════════════════════');
    print('║ [RECOMMENDATION] Starting recommendation engine...');
    print('╚══════════════════════════════════════════════════════════════');
    print('[RECOMMENDATION] Total books in library: ${books.length}');
    print('[RECOMMENDATION] Books already shown (Top Rated + Popular): ${usedIds.length}');
    print('[RECOMMENDATION] User checked-out book IDs (${checkedOutBookIds.length}): $checkedOutBookIds');
    print('[RECOMMENDATION] User favorite book IDs (${favoriteBookIds.length}): $favoriteBookIds');

    // Step 1: Build user category profile
    final borrowedCategories = <String>{};
    final favoriteCategories = <String>{};
    final userCategories = <String>{};

    for (final bookId in checkedOutBookIds) {
      try {
        final book = books.firstWhere((b) => b.id == bookId);
        borrowedCategories.add(book.category);
        userCategories.add(book.category);
        print('[RECOMMENDATION]   Borrowed book: "${book.title}" → category: "${book.category}"');
      } catch (_) {
        print('[RECOMMENDATION]   Borrowed book ID "$bookId" not found in book list (may be removed)');
      }
    }

    for (final bookId in favoriteBookIds) {
      try {
        final book = books.firstWhere((b) => b.id == bookId);
        favoriteCategories.add(book.category);
        userCategories.add(book.category);
        print('[RECOMMENDATION]   Favorite book: "${book.title}" → category: "${book.category}"');
      } catch (_) {
        print('[RECOMMENDATION]   Favorite book ID "$bookId" not found in book list (may be removed)');
      }
    }

    print('');
    print('[RECOMMENDATION] ── Category Profile ──');
    print('[RECOMMENDATION]   From borrowed books: $borrowedCategories');
    print('[RECOMMENDATION]   From favorite books: $favoriteCategories');
    print('[RECOMMENDATION]   Combined profile (${userCategories.length} categories): $userCategories');
    print('');

    // Step 2: Category-based matching
    print('[CATEGORY_MATCH] Scanning ${books.length} books for category matches...');
    var recommendedList = <Book>[];
    var categoryMatchCount = 0;
    var skippedReasons = <String, int>{
      'wrong_category': 0,
      'already_borrowed': 0,
      'already_favorited': 0,
      'already_shown': 0,
      'not_available': 0,
    };

    for (final book in books) {
      final categoryMatch = userCategories.contains(book.category);
      final isBorrowed = checkedOutBookIds.contains(book.id);
      final isFavorited = favoriteBookIds.contains(book.id);
      final isShown = usedIds.contains(book.id);

      if (!categoryMatch) {
        skippedReasons['wrong_category'] = skippedReasons['wrong_category']! + 1;
        continue;
      }
      if (isBorrowed) {
        skippedReasons['already_borrowed'] = skippedReasons['already_borrowed']! + 1;
        print('[CATEGORY_MATCH]   SKIP "${book.title}" — already borrowed');
        continue;
      }
      if (isFavorited) {
        skippedReasons['already_favorited'] = skippedReasons['already_favorited']! + 1;
        print('[CATEGORY_MATCH]   SKIP "${book.title}" — already favorited');
        continue;
      }
      if (isShown) {
        skippedReasons['already_shown'] = skippedReasons['already_shown']! + 1;
        print('[CATEGORY_MATCH]   SKIP "${book.title}" — already in Top Rated / Popular');
        continue;
      }
      if (!book.isAvailable) {
        skippedReasons['not_available'] = skippedReasons['not_available']! + 1;
        print('[CATEGORY_MATCH]   SKIP "${book.title}" — no copies available');
        continue;
      }

      categoryMatchCount++;
      final score = book.rating;
      print('[CATEGORY_MATCH]   ✓ MATCH "${book.title}" [category: ${book.category}, rating: ${score.toStringAsFixed(1)}, copies: ${book.availableCopies}/${book.totalCopies}]');
      recommendedList.add(book);
    }

    print('');
    print('[CATEGORY_MATCH] ── Results ──');
    print('[CATEGORY_MATCH]   Category matches found: $categoryMatchCount');
    print('[CATEGORY_MATCH]   Skipped (wrong category): ${skippedReasons['wrong_category']}');
    print('[CATEGORY_MATCH]   Skipped (already borrowed): ${skippedReasons['already_borrowed']}');
    print('[CATEGORY_MATCH]   Skipped (already favorited): ${skippedReasons['already_favorited']}');
    print('[CATEGORY_MATCH]   Skipped (already shown): ${skippedReasons['already_shown']}');
    print('[CATEGORY_MATCH]   Skipped (unavailable): ${skippedReasons['not_available']}');

    recommendedList.shuffle();
    print('[CATEGORY_MATCH]   Shuffled ${recommendedList.length} candidates for variety');
    print('');

    // Step 3: Random fallback if < 4 matches
    String recommendationSource = 'category_match';
    if (recommendedList.length < 4) {
      print('[FALLBACK_RANDOM] Category matches (${recommendedList.length}) < 4 — filling with random available books...');
      final needed = 4 - recommendedList.length;
      var others = books.where((book) {
        return !checkedOutBookIds.contains(book.id) &&
            !favoriteBookIds.contains(book.id) &&
            !usedIds.contains(book.id) &&
            book.isAvailable &&
            !recommendedList.contains(book);
      }).toList();
      others.shuffle();
      final randomFill = others.take(needed).toList();
      for (final book in randomFill) {
        print('[FALLBACK_RANDOM]   + "${book.title}" [category: ${book.category}, rating: ${book.rating.toStringAsFixed(1)}]');
      }
      recommendedList.addAll(randomFill);
      if (randomFill.isNotEmpty) {
        recommendationSource = recommendedList.length == randomFill.length
            ? 'random_fallback'
            : 'category_match + random_fallback';
      }
      print('[FALLBACK_RANDOM]   Added ${randomFill.length} random books (${others.length} candidates available)');
      print('');
    }

    // Step 4: Top-rated fallback if still empty
    if (recommendedList.isEmpty) {
      print('[FALLBACK_TOP_RATED] No recommendations found at all — falling back to top-rated books...');
      var fallback = books
          .where((b) => !usedIds.contains(b.id))
          .toList()
        ..sort((a, b) => b.rating.compareTo(a.rating));
      recommendedList = fallback.take(4).toList();
      recommendationSource = 'top_rated_fallback';
      for (final book in recommendedList) {
        print('[FALLBACK_TOP_RATED]   + "${book.title}" [rating: ${book.rating.toStringAsFixed(1)}, category: ${book.category}]');
      }
      print('[FALLBACK_TOP_RATED]   Selected ${recommendedList.length} top-rated books from ${fallback.length} candidates');
      print('');
    } else {
      recommendedList = recommendedList.take(4).toList();
    }
    usedIds.addAll(recommendedList.map((b) => b.id));

    // Final summary
    print('╔══════════════════════════════════════════════════════════════');
    print('║ [RECOMMENDATION] ✅ FINAL RESULTS');
    print('╠══════════════════════════════════════════════════════════════');
    print('║ Source: $recommendationSource');
    print('║ Books selected: ${recommendedList.length}');
    for (var i = 0; i < recommendedList.length; i++) {
      final b = recommendedList[i];
      print('║   ${i + 1}. "${b.title}" by ${b.author} [${b.category}] ⭐${b.rating.toStringAsFixed(1)}');
    }
    print('╚══════════════════════════════════════════════════════════════');
    print('');

    // --- 4. Recent Additions ---
    final recent = books
        .where((b) => !usedIds.contains(b.id))
        .toList()
      ..sort((a, b) => b.publishYear.compareTo(a.publishYear));
    final recentList = recent.take(4).toList();
    usedIds.addAll(recentList.map((b) => b.id));

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: onProfileTap,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.primary.withOpacity(0.2),
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: colorScheme.primary.withOpacity(0.1),
                            child: Text(
                              user.initials,
                              style: TextStyle(
                                color: colorScheme.primary, 
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hello, ${user.firstName}',
                              style: TextStyle(
                                fontSize: 18, 
                                fontWeight: FontWeight.w800,
                                color: colorScheme.onSurface,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'What will you read today?',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colorScheme.onSurface.withOpacity(0.55),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        child: IconButton(
                          onPressed: onRefresh,
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                          tooltip: 'Refresh',
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: onNotificationsTap,
                          tooltip: 'Notifications',
                          icon: unreadNotifications > 0
                              ? Badge(
                                  backgroundColor: const Color(0xFFEF4444),
                                  label: Text('$unreadNotifications'),
                                  child: const Icon(Icons.notifications_outlined, size: 20),
                                )
                              : const Icon(Icons.notifications_outlined, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Hero Banner Card
              SliverToBoxAdapter(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        colorScheme.primary,
                        colorScheme.primary.withOpacity(0.8),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.primary.withOpacity(0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.trending_up_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Featured',
                              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Discover Amazing Books',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Browse our collection of ${books.length} books across multiple genres',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Top Rated (Horizontal slider for premium UI) ──
              _buildSectionTitle(context, Icons.star_rounded, Colors.amber.shade700, 'Top Rated'),
              SliverToBoxAdapter(
                child: _buildHorizontalList(context, topRatedList),
              ),

              // ── Popular Now (Horizontal slider for premium UI) ──
              if (popularList.isNotEmpty) ...[
                _buildSectionTitle(context, Icons.local_fire_department_rounded, Colors.orange.shade700, 'Popular Now'),
                SliverToBoxAdapter(
                  child: _buildHorizontalList(context, popularList),
                ),
              ],

              // ── Recommended for You (Vertical list) ──
              _buildSectionTitle(context, Icons.recommend_rounded, Colors.blue.shade700, 'Recommended for You'),
              _buildVerticalBookList(context, recommendedList),

              // ── Recent Additions (Vertical list) ──
              _buildSectionTitle(context, Icons.schedule_rounded, Colors.green.shade700, 'Recent Additions'),
              _buildVerticalBookList(context, recentList),
              
              const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, IconData icon, Color iconColor, String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18, 
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalList(BuildContext context, List<Book> list) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 204,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final book = list[index];
          return GestureDetector(
            onTap: () => _showBookDetails(context, book),
            child: Container(
              width: 112,
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cover Image Container with drop shadow
                  Container(
                    height: 140,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.4 : 0.12),
                          blurRadius: 5,
                          offset: const Offset(1, 3),
                        ),
                      ],
                    ),
                    child: EntityImage(
                      url: book.imageUrl,
                      width: 112,
                      height: 140,
                      fallbackIcon: Icons.book_rounded,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.star_rounded, color: Colors.amber.shade700, size: 12),
                      const SizedBox(width: 2),
                      Text(
                        book.rating.toStringAsFixed(1),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVerticalBookList(BuildContext context, List<Book> list) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final book = list[index];
            return MobileBookCard(
              book: book,
              isCheckedOut: checkedOutBookIds.contains(book.id),
              isFavorite: favoriteBookIds.contains(book.id),
              onTap: () => _showBookDetails(context, book),
              onToggleFavorite: () => onToggleFavorite(book.id),
            );
          },
          childCount: list.length,
        ),
      ),
    );
  }
}
