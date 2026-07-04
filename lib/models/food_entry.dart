import 'dart:convert';

enum MealType { breakfast, lunch, dinner, snack }

class FoodItem {
  final String imagePath; // Local path or base64 data URL
  final String caption; // Text description of this specific item

  FoodItem({required this.imagePath, required this.caption});

  Map<String, dynamic> toMap() {
    return {'imagePath': imagePath, 'caption': caption};
  }

  factory FoodItem.fromMap(Map<String, dynamic> map) {
    return FoodItem(
      imagePath: map['imagePath'] ?? '',
      caption: map['caption'] ?? '',
    );
  }

  String toJson() => json.encode(toMap());

  factory FoodItem.fromJson(String source) =>
      FoodItem.fromMap(json.decode(source));
}

class FoodEntry {
  final String id;
  final DateTime dateTime;
  final String foodName;
  final List<FoodItem>
  items; // Multiple food items, each with a picture and custom caption
  final MealType mealType;
  final String? notes;

  FoodEntry({
    required this.id,
    required this.dateTime,
    required this.foodName,
    required this.items,
    required this.mealType,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'dateTime': dateTime.toIso8601String(),
      'foodName': foodName,
      'items': items.map((x) => x.toMap()).toList(),
      'mealType': mealType.name,
      'notes': notes,
    };
  }

  factory FoodEntry.fromMap(Map<String, dynamic> map) {
    List<FoodItem> foodItems = [];
    if (map['items'] != null) {
      foodItems = List<FoodItem>.from(
        (map['items'] as List).map(
          (x) => FoodItem.fromMap(x as Map<String, dynamic>),
        ),
      );
    } else if (map['imagePaths'] != null) {
      // Backward compatibility with version 2.0 (list of strings)
      final paths = List<String>.from(map['imagePaths']);
      foodItems = paths
          .map((path) => FoodItem(imagePath: path, caption: ''))
          .toList();
    } else if (map['imagePath'] != null) {
      // Backward compatibility with version 1.0 (single string)
      foodItems = [
        FoodItem(imagePath: map['imagePath'] as String, caption: ''),
      ];
    }

    return FoodEntry(
      id: map['id'] ?? '',
      dateTime: DateTime.parse(map['dateTime']),
      foodName: map['foodName'] ?? '',
      items: foodItems,
      mealType: MealType.values.firstWhere(
        (e) => e.name == map['mealType'],
        orElse: () => MealType.snack,
      ),
      notes: map['notes'],
    );
  }

  String toJson() => json.encode(toMap());

  factory FoodEntry.fromJson(String source) =>
      FoodEntry.fromMap(json.decode(source));
}
