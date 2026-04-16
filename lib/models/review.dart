class Review {
  final String id;
  final String bookId;
  final String userId;
  final String userName;
  int rating;
  final String comment;
  final DateTime createdAt;

  Review({
    required this.id,
    required this.bookId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  /// Parse from API response — handles various field name conventions.
  factory Review.fromJson(Map<String, dynamic> json) {
    // Extract user id and name from nested user object or flat field
    String userId = '';
    String userName = 'Anonymous';
    if (json['user'] is Map) {
      userId = (json['user']['_id'] ?? json['user']['id'])?.toString() ?? '';
      userName = json['user']['name']?.toString() ??
          json['user']['Name']?.toString() ??
          'Anonymous';
    } else {
      userId = json['userId']?.toString() ?? json['user']?.toString() ?? '';
      userName = json['userName']?.toString() ?? 'Anonymous';
    }

    return Review(
      id: (json['_id'] ?? json['id'])?.toString() ?? '',
      bookId: (json['bookId'] ?? json['book'] ?? json['bookID'])?.toString() ?? '',
      userId: userId,
      userName: userName,
      rating: (json['rating'] as num?)?.toInt() ?? (json['star'] as num?)?.toInt() ?? 0,
      comment: json['comment']?.toString() ?? json['text']?.toString() ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bookId': bookId,
      'userName': userName,
      'rating': rating,
      'comment': comment,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
