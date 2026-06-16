import 'package:flutter/material.dart';
import '../features/books/book_pdf_viewer.dart';
import '../models/book.dart';
import 'entity_image.dart';

/// A card that displays a book summary with an interactive favorite button.
///
/// The card itself is responsible for its own "processing" visual state so
/// that the UI never freezes waiting for a parent rebuild.
class MobileBookCard extends StatefulWidget {
  final Book book;
  final bool isCheckedOut;
  final bool isFavorite;
  final VoidCallback onTap;

  /// Optional async callback invoked when the user taps the star button.
  /// If null, the star button is hidden.
  final Future<void> Function()? onToggleFavorite;

  const MobileBookCard({
    super.key,
    required this.book,
    required this.isCheckedOut,
    this.isFavorite = false,
    required this.onTap,
    this.onToggleFavorite,
  });

  @override
  State<MobileBookCard> createState() => _MobileBookCardState();
}

class _MobileBookCardState extends State<MobileBookCard>
    with SingleTickerProviderStateMixin {
  bool _isProcessing = false;

  late AnimationController _animController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 50),
    ]).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleFavoriteTap() async {
    if (_isProcessing || widget.onToggleFavorite == null) return;
    setState(() => _isProcessing = true);
    _animController.forward(from: 0.0);
    try {
      await widget.onToggleFavorite!();
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151B2C) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Book Cover ────────────────────────────────────────────────
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BookPdfViewer(book: widget.book),
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(isDark ? 0.4 : 0.15),
                              blurRadius: 6,
                              offset: const Offset(2, 3),
                            ),
                          ],
                        ),
                        width: 90,
                        height: 124,
                        child: EntityImage(
                          url: widget.book.imageUrl,
                          width: 90,
                          height: 124,
                          fallbackIcon: Icons.book,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (!widget.book.isAvailable)
                      Container(
                        width: 90,
                        height: 124,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: Colors.black.withOpacity(0.55),
                        ),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Out',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11, 
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    if (widget.isCheckedOut)
                      Positioned(
                        top: -4,
                        left: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: [
                              BoxShadow(
                                color: colorScheme.primary.withOpacity(0.3),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Text(
                            'Yours',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    // Favorite badge on the cover (read-only indicator)
                    if (widget.isFavorite && !widget.isCheckedOut)
                      Positioned(
                        top: -4,
                        left: -4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade500,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.star,
                              color: Colors.white, size: 12),
                        ),
                      ),
                  ],
                ),

                const SizedBox(width: 16),

                // ── Book Info ─────────────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title row with favorite button
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              widget.book.title,
                              style: TextStyle(
                                fontSize: 15, 
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                                letterSpacing: -0.3,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          // ── Favourite Button ──────────────────────────────
                          if (widget.onToggleFavorite != null)
                            ScaleTransition(
                              scale: _scaleAnim,
                              child: SizedBox(
                                width: 32,
                                height: 32,
                                child: _isProcessing
                                    ? Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: colorScheme.primary,
                                        ),
                                      )
                                    : IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        icon: AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 200),
                                          transitionBuilder: (child, anim) =>
                                              ScaleTransition(
                                                  scale: anim, child: child),
                                          child: Icon(
                                            widget.isFavorite
                                                ? Icons.star_rounded
                                                : Icons.star_outline_rounded,
                                            key: ValueKey(widget.isFavorite),
                                            color: widget.isFavorite
                                                ? Colors.amber.shade600
                                                : colorScheme.onSurface
                                                    .withOpacity(0.4),
                                            size: 24,
                                          ),
                                        ),
                                        tooltip: widget.isFavorite
                                            ? 'Remove from favorites'
                                            : 'Add to favorites',
                                        onPressed: _handleFavoriteTap,
                                      ),
                              ),
                            ),
                          // ─────────────────────────────────────────────────
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.book.author,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface.withOpacity(0.6),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      // Category Chip
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          widget.book.category,
                          style: TextStyle(
                            fontSize: 11, 
                            fontWeight: FontWeight.bold,
                            color: colorScheme.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.star_rounded,
                                  color: Colors.amber.shade600, size: 18),
                              const SizedBox(width: 4),
                              Text(
                                widget.book.rating.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.menu_book_rounded,
                                size: 16,
                                color: widget.book.isAvailable
                                    ? colorScheme.onSurface.withOpacity(0.5)
                                    : const Color(0xFFEF4444),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${widget.book.availableCopies} / ${widget.book.totalCopies} av.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: widget.book.isAvailable
                                      ? colorScheme.onSurface.withOpacity(0.6)
                                      : const Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
