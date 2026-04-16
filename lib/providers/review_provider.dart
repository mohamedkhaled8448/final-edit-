import 'package:flutter/material.dart';
import '../models/review.dart';
import '../core/api/api_service.dart';

/// Manages comments and ratings for a single book via the backend API.
class ReviewProvider extends ChangeNotifier {
  List<Review> _reviews = [];
  bool _isLoading = false;
  String? _error;
  double _apiAverageRating = 0.0;
  int _apiRatingCount = 0;

  List<Review> get reviews => _reviews;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get reviewCount => _reviews.length;

  double get averageRating {
    // Only count ratings from users who have approved comments (visible reviews)
    final rated = _reviews.where((r) => r.rating > 0).toList();
    if (rated.isNotEmpty) {
      final total = rated.fold<int>(0, (sum, r) => sum + r.rating);
      return total / rated.length;
    }
    // Fallback to API-provided average if no cross-referenced data
    if (_apiRatingCount > 0) return _apiAverageRating;
    return 0.0;
  }

  int get ratingCount {
    // Count only reviews that have a rating (approved comments with matched ratings)
    final rated = _reviews.where((r) => r.rating > 0).length;
    if (rated > 0) return rated;
    return _apiRatingCount;
  }

  // ================= LOAD COMMENTS + RATINGS =================
  Future<void> loadAll(String bookId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Fetch comments and ratings in parallel
      final results = await Future.wait([
        ApiService.getComments(bookId),
        ApiService.getRatings(bookId),
      ]);

      // Parse comments
      final commentsData = results[0] as List<Map<String, dynamic>>;
      _reviews = commentsData.map((j) => Review.fromJson(j)).toList();

      // Parse ratings
      final ratingsData = results[1] as Map<String, dynamic>;
      _apiAverageRating = (ratingsData['average'] as num?)?.toDouble() ??
          (ratingsData['averageRating'] as num?)?.toDouble() ??
          (ratingsData['rating'] as num?)?.toDouble() ??
          0.0;
      _apiRatingCount = (ratingsData['count'] as num?)?.toInt() ??
          (ratingsData['totalRatings'] as num?)?.toInt() ??
          0;

      // Cross-reference: match each comment's user with their rating
      final rawRatings = ratingsData['_rawRatings'] as List<dynamic>? ?? [];
      final ratingByUser = <String, int>{};
      for (final r in rawRatings) {
        if (r is Map<String, dynamic>) {
          final uid = (r['user'] is Map ? (r['user']['_id'] ?? r['user']['id']) : r['user'])?.toString() ?? '';
          final star = (r['star'] as num?)?.toInt() ?? 0;
          if (uid.isNotEmpty) ratingByUser[uid] = star;
        }
      }
      for (final review in _reviews) {
        if (review.userId.isNotEmpty && ratingByUser.containsKey(review.userId)) {
          review.rating = ratingByUser[review.userId]!;
        }
      }

      print("✅ Loaded ${_reviews.length} comments, avg rating: $_apiAverageRating");
    } on ApiException catch (e) {
      print("❌ Load reviews error: ${e.message}");
      _error = e.message;
      // Keep existing data on error so UI isn't blank
    } catch (e) {
      print("❌ Load reviews error: $e");
      _error = 'Failed to load reviews';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ================= ADD COMMENT (independent) =================
  Future<bool> addComment(String bookId, String comment) async {
    if (comment.trim().isEmpty) {
      print("⚠️ addComment skipped: comment is empty");
      return false;
    }
    try {
      print("📝 addComment called: bookId=$bookId, comment=$comment");
      final response = await ApiService.addComment(
        bookId: bookId,
        comment: comment,
      );
      print("✅ Comment submitted successfully, response: $response");
      await loadAll(bookId);
      return true;
    } on ApiException catch (e) {
      print("❌ Add comment API error: statusCode=${e.statusCode}, message=${e.message}");
      _error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      print("❌ Add comment unexpected error: $e");
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ================= ADD RATING (independent) =================
  Future<bool> addRating(String bookId, int rating) async {
    if (rating <= 0) {
      print("⚠️ addRating skipped: rating is $rating (must be > 0)");
      return false;
    }
    try {
      print("⭐ addRating called: bookId=$bookId, rating=$rating");
      print("⭐ Rating value being sent: $rating");
      final response = await ApiService.addRating(
        bookId: bookId,
        rating: rating,
      );
      print("⭐ Rating request response: $response");
      print("✅ Rating submitted successfully");
      await loadAll(bookId);
      return true;
    } on ApiException catch (e) {
      print("❌ Add rating API error: statusCode=${e.statusCode}, message=${e.message}");
      _error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      print("❌ Add rating unexpected error: $e");
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ================= DELETE COMMENT =================
  Future<bool> deleteReview(String reviewId) async {
    // Optimistic remove
    final removedIndex = _reviews.indexWhere((r) => r.id == reviewId);
    Review? removed;
    if (removedIndex != -1) {
      removed = _reviews[removedIndex];
      _reviews.removeAt(removedIndex);
      notifyListeners();
    }

    try {
      await ApiService.deleteComment(reviewId);
      return true;
    } on ApiException catch (e) {
      print("❌ Delete review error: ${e.message}");
      _error = e.message;
      // Rollback on failure
      if (removed != null) {
        _reviews.insert(removedIndex, removed);
      }
      notifyListeners();
      return false;
    } catch (e) {
      print("❌ Delete review error: $e");
      _error = 'Failed to delete review';
      if (removed != null) {
        _reviews.insert(removedIndex, removed);
      }
      notifyListeners();
      return false;
    }
  }

  // ================= SUBMIT RATING ONLY =================
  Future<bool> submitRating(String bookId, int rating) async {
    try {
      await ApiService.addRating(bookId: bookId, rating: rating);
      // Reload to get updated average
      await loadAll(bookId);
      return true;
    } catch (e) {
      print("❌ Submit rating error: $e");
      _error = 'Failed to submit rating';
      notifyListeners();
      return false;
    }
  }
}
