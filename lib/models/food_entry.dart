import 'dart:convert';

enum MealType { breakfast, lunch, dinner, snack }

class FoodEntry {
  final String id;
  final DateTime dateTime;
  final String foodName;
  final String? imagePath; // Local path or base64 data URL
  final MealType mealType;
  final String? notes;

  FoodEntry({
    required this.id,
    required this.dateTime,
    required this.foodName,
    this.imagePath,
    required this.mealType,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'dateTime': dateTime.toIso8601String(),
      'foodName': foodName,
      'imagePath': imagePath,
      'mealType': mealType.name,
      'notes': notes,
    };
  }

  factory FoodEntry.fromMap(Map<String, dynamic> map) {
    return FoodEntry(
      id: map['id'] ?? '',
      dateTime: DateTime.parse(map['dateTime']),
      foodName: map['foodName'] ?? '',
      imagePath: map['imagePath'],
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
