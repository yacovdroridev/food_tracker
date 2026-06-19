import 'dart:convert';

enum MealType { breakfast, lunch, dinner, snack }

class FoodEntry {
  final String id;
  final DateTime dateTime;
  final String foodName;
  final List<String> imagePaths; // Local paths or base64 data URLs
  final MealType mealType;
  final String? notes;

  FoodEntry({
    required this.id,
    required this.dateTime,
    required this.foodName,
    required this.imagePaths,
    required this.mealType,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'dateTime': dateTime.toIso8601String(),
      'foodName': foodName,
      'imagePaths': imagePaths,
      'mealType': mealType.name,
      'notes': notes,
    };
  }

  factory FoodEntry.fromMap(Map<String, dynamic> map) {
    // Graceful backward compatibility handling for older single imagePath entries
    List<String> paths = [];
    if (map['imagePaths'] != null) {
      paths = List<String>.from(map['imagePaths']);
    } else if (map['imagePath'] != null) {
      paths = [map['imagePath'] as String];
    }

    return FoodEntry(
      id: map['id'] ?? '',
      dateTime: DateTime.parse(map['dateTime']),
      foodName: map['foodName'] ?? '',
      imagePaths: paths,
      mealType: MealType.values.firstWhere(
        (e) => e.name == map['mealType'],
        orElse: () => MealType.snack,
      ),
      notes: map['notes'],
    );
  }

  String toJson() => json.encode(toMap());

  factory FoodEntry.fromJson(String source) => FoodEntry.fromMap(json.decode(source));
}
