import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

class FoodRecognitionService {
  static final FoodRecognitionService _instance = FoodRecognitionService._();
  factory FoodRecognitionService() => _instance;

  FoodRecognitionService._();

  ImageLabeler? _labeler;
  bool _isInitialized = false;

  static const _foodKeywords = [
    'food', 'fruit', 'vegetable', 'bread', 'rice', 'pasta', 'meat', 'chicken',
    'fish', 'egg', 'cheese', 'milk', 'coffee', 'tea', 'water', 'juice',
    'salad', 'soup', 'sandwich', 'pizza', 'burger', 'hot dog', 'fries',
    'cake', 'cookie', 'chocolate', 'ice cream', 'yogurt', 'apple', 'banana',
    'orange', 'grape', 'strawberry', 'tomato', 'carrot', 'potato', 'onion',
    'garlic', 'pepper', 'lettuce', 'cucumber', 'avocado', 'mango', 'peach',
    'watermelon', 'pineapple', 'lemon', 'lime', 'blueberry', 'raspberry',
    'cereal', 'oatmeal', 'pancake', 'waffle', 'croissant', 'bagel', 'muffin',
    'donut', 'pie', 'tart', 'pudding', 'honey', 'sugar', 'salt', 'butter',
    'oil', 'vinegar', 'sauce', 'dressing', 'spice', 'herb', 'basil', 'mint',
    'cinnamon', 'vanilla', 'almond', 'walnut', 'peanut', 'cashew', 'pistachio',
    'sunflower', 'pumpkin', 'sesame', 'flour', 'yeast', 'dough', 'noodle',
    'sushi', 'ramen', 'curry', 'stew', 'roast', 'grill', 'steak', 'pork',
    'beef', 'lamb', 'duck', 'turkey', 'shrimp', 'crab', 'lobster', 'clam',
    'oyster', 'squid', 'octopus', 'seaweed', 'tofu', 'bean', 'lentil', 'pea',
    'corn', 'broccoli', 'cauliflower', 'asparagus', 'mushroom', 'olive',
    'pickle', 'radish', 'beet', 'celery', 'zucchini', 'eggplant', 'squash',
    'pomegranate', 'fig', 'date', 'raisin', 'prune', 'apricot', 'plum',
    'cherry', 'kiwi', 'coconut', 'papaya', 'guava', 'lychee', 'dragonfruit',
    'durian', 'jackfruit', 'passion fruit', 'persimmon', 'quince', 'rhubarb',
    'kombucha', 'smoothie', 'milkshake', 'espresso', 'cappuccino', 'latte',
    'mocha', 'macchiato', 'americano', 'matcha', 'chai', 'horlicks',
    'breakfast', 'lunch', 'dinner', 'snack', 'meal', 'dish', 'plate', 'bowl',
    'cup', 'glass', 'bottle', 'can', 'pack', 'wrapper', 'tray', 'serving',
    'מזון', 'פירות', 'ירקות', 'לחם', 'אורז', 'פסטה', 'בשר', 'עוף', 'דג',
    'ביצה', 'גבינה', 'חלב', 'קפה', 'תה', 'מים', 'מיץ', 'סלט', 'מרק',
    'כריך', 'פיצה', 'המבורגר', 'עוגה', 'עוגייה', 'שוקולד', 'גלידה',
    'יוגורט', 'תפוח', 'בננה', 'תפוז', 'ענב', 'תות', 'עגבניה', 'גזר',
    'בצל', 'שום', 'פלפל', 'חסה', 'מלפפון', 'אבוקדו', 'מנגו', 'אפרסק',
    'אבטיח', 'אננס', 'לימון', 'ליים', 'אוכמניות', 'שזיפים', 'רימון',
    'תמר', 'צימוקים', 'שיפוני', 'שעועית', 'אפונה', 'תפוח אדמה', 'פטה',
    'במבה', 'בורס', 'קרקר', 'עוגיית שמרים', 'סנסת', 'פנקייק', 'וופל',
  ];

  Future<void> initialize() async {
    if (_isInitialized) return;
    final options = ImageLabelerOptions(
      // Low threshold: we prefer showing that the app tried to understand the
      // image over failing silently when ML Kit is uncertain.
      confidenceThreshold: 0.1,
    );
    _labeler = ImageLabeler(options: options);
    _isInitialized = true;
  }

  Future<List<String>> recognizeFoodItems(String imagePath) async {
    if (imagePath.isEmpty) {
      return [];
    }
    if (_isInitialized == false) await initialize();
    final file = File(imagePath);
    if (!await file.exists()) {
      return [];
    }
    try {
      final labels = await _labeler!.processImage(InputImage.fromFilePath(file.path));
      final foodLabels = <String>[];
      for (final label in labels) {
        final text = label.label.toLowerCase();
        final confidence = label.confidence;
        final isFood = _foodKeywords.any((kw) => text.contains(kw.toLowerCase()));
        if (isFood && confidence > 0.2) {
          foodLabels.add(translateLabel(label.label));
        }
      }
      return foodLabels;
    } catch (e) {
      debugPrint('Error in recognizeFoodItems: $e');
      return [];
    }
  }

  Future<List<String>> recognizeAllLabels(String imagePath) async {
    if (imagePath.isEmpty) {
      return [];
    }
    if (_isInitialized == false) await initialize();
    final file = File(imagePath);
    if (!await file.exists()) {
      return [];
    }
    try {
      final labels = await _labeler!.processImage(InputImage.fromFilePath(file.path));
      return labels.map((l) => l.label).toList();
    } catch (e) {
      debugPrint('Error in recognizeAllLabels: $e');
      return [];
    }
  }

  Future<String?> getFirstFoodLabelRaw(String imagePath) async {
    if (imagePath.isEmpty) {
      debugPrint('getFirstFoodLabelRaw: imagePath is null or empty');
      return null;
    }
    if (_isInitialized == false) {
      debugPrint('getFirstFoodLabelRaw: initializing labeler...');
      await initialize();
    }
    final file = File(imagePath);
    if (!await file.exists()) {
      debugPrint('getFirstFoodLabelRaw: file does not exist at $imagePath');
      return null;
    }
    try {
      debugPrint('getFirstFoodLabelRaw: processing image...');
      final labels = await _labeler!.processImage(InputImage.fromFilePath(file.path));
      debugPrint('getFirstFoodLabelRaw: got ${labels.length} labels');
      for (final label in labels) {
        debugPrint('  Label: ${label.label}, confidence: ${label.confidence}');
        if (label.confidence > 0.2) {
          final isFood = _foodKeywords.any((kw) => label.label.toLowerCase().contains(kw.toLowerCase()));
          if (isFood) {
            debugPrint('  -> Matched food keyword, returning: ${label.label}');
            return label.label;
          }
        }
      }
      debugPrint('getFirstFoodLabelRaw: no food labels found above threshold');
      return null;
    } catch (e) {
      debugPrint('Error in getFirstFoodLabelRaw: $e');
      return null;
    }
  }

  static String translateLabel(String label) {
    final map = {
      'Food': 'מזון',
      'Fruit': 'פירות',
      'Vegetable': 'ירקות',
      'Bread': 'לחם',
      'Rice': 'אורז',
      'Pasta': 'פסטה',
      'Meat': 'בשר',
      'Chicken': 'עוף',
      'Fish': 'דג',
      'Egg': 'ביצה',
      'Cheese': 'גבינה',
      'Milk': 'חלב',
      'Coffee': 'קפה',
      'Tea': 'תה',
      'Water': 'מים',
      'Juice': 'מיץ',
      'Salad': 'סלט',
      'Soup': 'מרק',
      'Sandwich': 'כריך',
      'Pizza': 'פיצה',
      'Burger': 'המבורגר',
      'Hot dog': 'נקח׳',
      'French fries': 'צ׳יפס',
      'Cake': 'עוגה',
      'Cookie': 'עוגייה',
      'Chocolate': 'שוקולד',
      'Ice cream': 'גלידה',
      'Yogurt': 'יוגורט',
      'Apple': 'תפוח',
      'Banana': 'בננה',
      'Orange': 'תפוז',
      'Grape': 'ענב',
      'Strawberry': 'תות',
      'Tomato': 'עגבניה',
      'Carrot': 'גזר',
      'Potato': 'תפוח אדמה',
      'Onion': 'בצל',
      'Garlic': 'שום',
      'Pepper': 'פלפל',
      'Lettuce': 'חסה',
      'Cucumber': 'מלפפון',
      'Avocado': 'אבוקדו',
      'Mango': 'מנגו',
      'Peach': 'אפרסק',
      'Watermelon': 'אבטיח',
      'Pineapple': 'אננס',
      'Lemon': 'לימון',
      'Lime': 'ליים',
      'Blueberry': 'אוכמניה',
      'Raspberry': 'פטל',
      'Cereal': 'דגני בוקר',
      'Oatmeal': 'שיפון',
      'Pancake': 'פנקייק',
      'Waffle': 'וופל',
      'Croissant': 'קרואסון',
      'Bagel': 'בגל',
      'Muffin': 'מאפין',
      'Donut': 'דונאט',
      'Honey': 'דבש',
      'Butter': 'חמאה',
      'Olive oil': 'שמן זית',
      'Herb': 'עשבי תיבול',
      'Basil': 'בזיליקום',
      'Cinnamon': 'קינמון',
      'Almond': 'שקד',
      'Peanut': 'בוטן',
      'Flour': 'קמח',
      'Noodle': 'נודלס',
      'Sushi': 'סושי',
      'Ram': 'ראמן',
      'Curry': 'קארי',
      'Steak': 'סטייק',
      'Shrimp': 'שרימפס',
      'Crab': 'סרטן',
      'Tofu': 'טופו',
      'Bean': 'שעועית',
      'Corn': 'תירס',
      'Broccoli': 'ברוקולי',
      'Cauliflower': 'כרובית',
      'Mushroom': 'פטריה',
      'Olive': 'זית',
      'Pomegranate': 'רימון',
      'Coconut': 'קוקוס',
      'Kiwi': 'קיווי',
    };
    final l = label.trim().toLowerCase();
    for (final entry in map.entries) {
      if (l.contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }
    return label;
  }

  Future<void> dispose() async {
    await _labeler?.close();
    _isInitialized = false;
  }
}