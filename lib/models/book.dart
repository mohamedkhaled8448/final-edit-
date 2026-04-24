class Book {
  final String id;
  final String title;
  final String author;
  final String isbn;
  final String category;
  final String description;
  final String imageUrl;
  final int publishYear;
  int availableCopies;
  final int totalCopies;
  final double rating;

  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.isbn,
    required this.category,
    required this.description,
    required this.imageUrl,
    required this.publishYear,
    required this.availableCopies,
    required this.totalCopies,
    required this.rating,
  });

  bool get isAvailable => availableCopies > 0;

  factory Book.fromJson(Map<String, dynamic> json) {
    print("BOOK JSON: $json");
    return Book(
      id: (() {
        final id = (json['_id'] is Map ? json['_id']['\$oid'] : json['_id'])?.toString() ?? '';
        print("DEBUG: Book model extracted ID: $id from _id");
        return id;
      })(),
      title: json['title']?.toString() ?? '',
      author: json['author']?.toString() ?? '',
      isbn: json['isbn']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: json['abstract']?.toString() ?? json['description']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString() ?? json['coverImage']?.toString() ?? '',
      publishYear: int.tryParse(json['publish_year']?.toString() ?? '') ?? (json['publishYear'] as num?)?.toInt() ?? 0,
      availableCopies: (json['availableCopies'] as num?)?.toInt() ?? (json['countInStock'] as num?)?.toInt() ?? 0,
      totalCopies: (json['totalCopies'] as num?)?.toInt() ?? (json['copies'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? (json['ratingsAverage'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'isbn': isbn,
      'category': category,
      'description': description,
      'imageUrl': imageUrl,
      'publishYear': publishYear,
      'availableCopies': availableCopies,
      'totalCopies': totalCopies,
      'rating': rating,
    };
  }
}