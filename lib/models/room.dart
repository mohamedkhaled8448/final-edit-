// lib/models/room.dart
class Room {
  final String id;
  final String name;
  final int capacity;
  final String location;
  final List<String> features; // renamed from amenities; API may send 'features' or 'amenities'
  final String imageUrl;
  bool isAvailable;

  Room({
    required this.id,
    required this.name,
    required this.capacity,
    required this.location,
    required this.features,
    required this.imageUrl,
    required this.isAvailable,
  });

  /// Support both `_id` (MongoDB) and `id`, and both `features` and `amenities`.
  factory Room.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'] ?? json['amenities'] ?? [];
    return Room(
      id: (json['_id'] ?? json['id'])?.toString() ?? '',
      name: json['roomName']?.toString() ?? json['name']?.toString() ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      location: json['location']?.toString() ?? '',
      features: List<String>.from(rawFeatures),
      imageUrl: json['imageUrl']?.toString() ?? '',
      isAvailable: json['isAvailable'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'capacity': capacity,
      'location': location,
      'features': features,
      'imageUrl': imageUrl,
      'isAvailable': isAvailable,
    };
  }
}

