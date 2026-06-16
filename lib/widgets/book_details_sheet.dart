import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../features/books/book_pdf_viewer.dart';
import '../models/book.dart';
import '../providers/review_provider.dart';
import '../providers/user_provider.dart';
import 'entity_image.dart';
import 'review_card.dart';

class BookDetailsSheet extends StatefulWidget {
  final Book book;
  final bool isCheckedOut;
  final bool isFavorite;
  final VoidCallback onCheckout;

  /// Called when user taps the favorite button.
  /// The callback receives the bookId. Using a Future allows the sheet
  /// to show a loading indicator while the operation completes.
  final Future<void> Function() onToggleFavorite;

  const BookDetailsSheet({
    super.key,
    required this.book,
    required this.isCheckedOut,
    required this.isFavorite,
    required this.onCheckout,
    required this.onToggleFavorite,
  });

  @override
  State<BookDetailsSheet> createState() => _BookDetailsSheetState();
}

class _BookDetailsSheetState extends State<BookDetailsSheet>
    with SingleTickerProviderStateMixin {
  late bool _isFavorite;
  bool _isProcessing = false;

  /// Animation controller for the star scale bounce.
  late AnimationController _animController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.4), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.4, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleToggleFavorite() async {
    if (_isProcessing) return;

    setState(() {
      _isProcessing = true;
      _isFavorite = !_isFavorite; // Optimistic update
    });

    // Play bounce animation
    _animController.forward(from: 0.0);

    try {
      await widget.onToggleFavorite();
    } catch (_) {
      // Revert optimistic update on error
      if (mounted) {
        setState(() => _isFavorite = !_isFavorite);
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Book Details',
                      style: TextStyle(
                        fontSize: 20, 
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Row(
                      children: [
                        // ── Animated Favorite Button ──────────────────────
                        ScaleTransition(
                          scale: _scaleAnim,
                          child: Container(
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            margin: const EdgeInsets.only(right: 8),
                            child: IconButton(
                              tooltip: _isFavorite
                                  ? 'Remove from favorites'
                                  : 'Add to favorites',
                              onPressed:
                                  _isProcessing ? null : _handleToggleFavorite,
                              icon: _isProcessing
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colorScheme.primary,
                                      ),
                                    )
                                  : AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      transitionBuilder: (child, anim) =>
                                          ScaleTransition(
                                              scale: anim, child: child),
                                      child: Icon(
                                        _isFavorite
                                            ? Icons.star_rounded
                                            : Icons.star_border_rounded,
                                        key: ValueKey(_isFavorite),
                                        color: _isFavorite
                                            ? Colors.amber.shade600
                                            : colorScheme.onSurface.withOpacity(0.5),
                                        size: 24,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        // ─────────────────────────────────────────────────
                        Container(
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  children: [
                    // Book Cover — tap to open the bundled sample PDF
                    Center(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookPdfViewer(book: widget.book),
                          ),
                        ),
                        child: Container(
                          width: MediaQuery.of(context).size.width * 0.42,
                          height: MediaQuery.of(context).size.width * 0.58,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.5 : 0.2),
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: EntityImage(
                            url: widget.book.imageUrl,
                            width: MediaQuery.of(context).size.width * 0.42,
                            height: MediaQuery.of(context).size.width * 0.58,
                            fallbackIcon: Icons.book,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text(
                      widget.book.title,
                      style: TextStyle(
                        fontSize: 22, 
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.book.author,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurface.withOpacity(0.6),
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            widget.book.category,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade500.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.star_rounded, color: Colors.amber.shade700, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                '${widget.book.rating.toStringAsFixed(1)} / 5.0',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.amber.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Info rows
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2640) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? const Color(0xFF2E3856) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Column(
                        children: [
                          _InfoRow(
                            icon: Icons.calendar_today_rounded,
                            label: 'Published',
                            value: widget.book.publishYear.toString(),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(height: 1),
                          ),
                          _InfoRow(
                            icon: Icons.bookmark_added_rounded,
                            label: 'Availability',
                            value: '${widget.book.availableCopies} of ${widget.book.totalCopies} available',
                            valueColor: widget.book.isAvailable
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    const Text(
                      'About this book',
                      style: TextStyle(
                        fontSize: 16, 
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.book.description,
                      style: TextStyle(
                        color: colorScheme.onSurface.withOpacity(0.7),
                        height: 1.6,
                        fontSize: 14,
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    const Divider(),

                    // ── Reviews Section ─────────────────────────────
                    ChangeNotifierProvider(
                      create: (_) => ReviewProvider()..loadAll(widget.book.id),
                      child: _ReviewsSection(
                        bookId: widget.book.id,
                        currentUserId: Provider.of<UserProvider>(context, listen: false).currentUser?.id ?? '',
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),

              // Bottom Button
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: widget.isCheckedOut || !widget.book.isAvailable
                          ? null
                          : widget.onCheckout,
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        widget.isCheckedOut
                            ? 'Already Checked Out'
                            : widget.book.isAvailable
                                ? 'Checkout Book'
                                : 'Currently Unavailable',
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurface.withOpacity(0.5)),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              Flexible(
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: valueColor ?? colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Reviews Section
// ═══════════════════════════════════════════════════════════════════════════

class _ReviewsSection extends StatelessWidget {
  final String bookId;
  final String currentUserId;

  const _ReviewsSection({required this.bookId, required this.currentUserId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReviewProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (provider.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title & Write Review Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Reviews',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            TextButton.icon(
              onPressed: () {
                _showAddReviewDialog(context, bookId);
              },
              icon: const Icon(Icons.rate_review_outlined, size: 16),
              label: Text('Write Review', style: TextStyle(color: colorScheme.primary, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Rating Overview Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2640) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        provider.averageRating.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ 5',
                        style: TextStyle(fontSize: 14, color: colorScheme.onSurface.withOpacity(0.5)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Based on ${provider.reviewCount} reviews',
                    style: TextStyle(fontSize: 12, color: colorScheme.onSurface.withOpacity(0.5)),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    index < provider.averageRating.round()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: Colors.amber.shade600,
                    size: 24,
                  );
                }),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Reviews List
        if (provider.reviews.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.comment_bank_outlined, size: 40, color: colorScheme.onSurface.withOpacity(0.3)),
                  const SizedBox(height: 8),
                  Text(
                    'No reviews yet. Be the first!',
                    style: TextStyle(
                      color: colorScheme.onSurface.withOpacity(0.5),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemCount: provider.reviews.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final review = provider.reviews[index];
              final isOwn = review.userId == currentUserId;
              return ReviewCard(
                review: review,
                onDelete: isOwn ? () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete Review'),
                      content: const Text(
                          'Are you sure you want to delete this review?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    provider.deleteReview(review.id);
                  }
                } : null,
              );
            },
          ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Add Review Dialog
// ═══════════════════════════════════════════════════════════════════════════

void _showAddReviewDialog(BuildContext context, String bookId) {
  final provider = context.read<ReviewProvider>();

  int rating = 5;
  final controller = TextEditingController();

  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Add Review'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Rating Stars
          StatefulBuilder(
            builder: (context, setState) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  return IconButton(
                    icon: Icon(
                      index < rating ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber.shade600,
                      size: 32,
                    ),
                    onPressed: () {
                      setState(() {
                        rating = index + 1;
                      });
                    },
                  );
                }),
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Write your review...',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            final commentText = controller.text.trim();
            print("BOOK ID BEFORE PROVIDER: $bookId");
            print("⭐ Rating selected: $rating");
            print("💬 Comment entered: '$commentText'");

            bool commentSuccess = true;
            bool ratingSuccess = true;

            // 1) Send comment independently (if provided)
            if (commentText.isNotEmpty) {
              print("📤 Sending comment request...");
              commentSuccess = await provider.addComment(bookId, commentText);
              print("📥 Comment result: $commentSuccess");
            } else {
              print("⚠️ No comment entered — skipping comment API");
            }

            // 2) Send rating independently (if selected)
            if (rating > 0) {
              print("📤 Sending rating request with value: $rating");
              ratingSuccess = await provider.addRating(bookId, rating);
              print("📥 Rating result: $ratingSuccess");
            } else {
              print("⚠️ No rating selected — skipping rating API");
            }

            Navigator.pop(context);

            // Build feedback message
            String message;
            if (commentSuccess && ratingSuccess) {
              message = 'Review submitted!';
            } else if (!commentSuccess && !ratingSuccess) {
              message = provider.error ?? 'Failed to submit review';
            } else if (!commentSuccess) {
              message = 'Rating saved, but comment failed';
            } else {
              message = 'Comment saved, but rating failed';
            }

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
          },
          child: const Text('Submit'),
        ),
      ],
    ),
  );
}
