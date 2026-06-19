import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/food_entry.dart';

class FoodProvider extends ChangeNotifier {
  List<FoodEntry> _entries = [];
  String? _reminderTime;
  String? _geminiApiKey;
  bool _isLoading = true;

  List<FoodEntry> get entries => _entries;
  String? get reminderTime => _reminderTime;
  String? get geminiApiKey => _geminiApiKey;
  bool get isLoading => _isLoading;

  FoodProvider() {
    _loadData();
  }

  // Load saved entries and settings from SharedPreferences
  Future<void> _loadData() async {
    _isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Load Reminder Time
      _reminderTime = prefs.getString('reminder_time') ?? "13:00";
      
      // Load Gemini API Key
      _geminiApiKey = prefs.getString('gemini_api_key');

      // Load Food Entries
      final List<String>? savedList = prefs.getStringList('food_entries');
      if (savedList != null) {
        _entries = savedList.map((item) => FoodEntry.fromJson(item)).toList();
      }
    } catch (e) {
      debugPrint("Error loading food entries: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Save entries to SharedPreferences
  Future<void> _saveEntries() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final entriesJson = _entries.map((item) => item.toJson()).toList();
      await prefs.setStringList('food_entries', entriesJson);
    } catch (e) {
      debugPrint("Error saving food entries: $e");
    }
  }

  // Add a new food entry with multiple FoodItems
  Future<void> addEntry({
    required String foodName,
    required MealType mealType,
    required List<Map<String, dynamic>> itemsToSave, // keys: 'file' (XFile), 'caption' (String)
    String? notes,
  }) async {
    List<FoodItem> savedItems = [];

    for (int i = 0; i < itemsToSave.length; i++) {
      final file = itemsToSave[i]['file'] as XFile;
      final caption = itemsToSave[i]['caption'] as String;
      
      try {
        String savedImagePath;
        if (kIsWeb) {
          // On Web, read image bytes and save as base64 data URL
          final bytes = await file.readAsBytes();
          savedImagePath = 'data:image/png;base64,${base64Encode(bytes)}';
        } else {
          // On Mobile/Desktop, copy file to App Documents directory
          final appDir = await getApplicationDocumentsDirectory();
          final uniqueSuffix = '${DateTime.now().millisecondsSinceEpoch}_$i';
          final fileName = 'food_$uniqueSuffix${p.extension(file.path)}';
          final localFile = File(p.join(appDir.path, fileName));
          
          final bytes = await file.readAsBytes();
          await localFile.writeAsBytes(bytes);
          savedImagePath = localFile.path;
        }

        savedItems.add(FoodItem(imagePath: savedImagePath, caption: caption));
      } catch (e) {
        debugPrint("Error saving food image #$i: $e");
      }
    }

    final newEntry = FoodEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateTime: DateTime.now(),
      foodName: foodName,
      items: savedItems,
      mealType: mealType,
      notes: notes,
    );

    _entries.insert(0, newEntry);
    notifyListeners();
    await _saveEntries();
  }

  // Delete a food entry and all its local files
  Future<void> deleteEntry(String id) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index != -1) {
      final entry = _entries[index];
      
      // Delete all local image files if on Mobile
      if (!kIsWeb) {
        for (final item in entry.items) {
          try {
            final file = File(item.imagePath);
            if (await file.exists()) {
              await file.delete();
            }
          } catch (e) {
            debugPrint("Error deleting local image file (${item.imagePath}): $e");
          }
        }
      }

      _entries.removeAt(index);
      notifyListeners();
      await _saveEntries();
    }
  }

  // Update daily reminder time
  Future<void> setReminderTime(String time) async {
    _reminderTime = time;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('reminder_time', time);
    } catch (e) {
      debugPrint("Error saving reminder time: $e");
    }
  }

  // Update Gemini API Key
  Future<void> setGeminiApiKey(String? key) async {
    _geminiApiKey = key;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (key == null || key.trim().isEmpty) {
        await prefs.remove('gemini_api_key');
      } else {
        await prefs.setString('gemini_api_key', key.trim());
      }
    } catch (e) {
      debugPrint("Error saving Gemini API Key: $e");
    }
  }

  // Analyze image using Gemini AI
  Future<Map<String, dynamic>?> analyzeFoodImage(XFile imageFile) async {
    if (_geminiApiKey == null || _geminiApiKey!.isEmpty) {
      return null;
    }

    try {
      final bytes = await imageFile.readAsBytes();
      final content = [
        Content.multi([
          DataPart('image/png', bytes),
          TextPart(
            "Analyze the food in this photo. Return a strictly structured JSON in Hebrew. "
            "JSON structure MUST be exactly: "
            "{\n"
            "  \"name\": \"Short Hebrew name for this food item (max 3 words)\",\n"
            "  \"calories\": 120,\n"
            "  \"protein\": 5,\n"
            "  \"carbs\": 15,\n"
            "  \"fat\": 4,\n"
            "  \"description\": \"A short description or health tip in Hebrew (1 sentence)\"\n"
            "}"
          ),
        ])
      ];

      final model = GenerativeModel(
        model: 'gemini-1.5-flash',
        apiKey: _geminiApiKey!,
      );

      final response = await model.generateContent(content);
      final text = response.text;
      
      if (text != null) {
        // Strip Markdown block ticks if Gemini wrapped JSON in ```json ... ```
        String cleanJson = text.trim();
        if (cleanJson.startsWith('```')) {
          cleanJson = cleanJson.replaceFirst(RegExp(r'^```(json)?'), '');
          if (cleanJson.endsWith('```')) {
            cleanJson = cleanJson.substring(0, cleanJson.length - 3);
          }
          cleanJson = cleanJson.trim();
        }

        final Map<String, dynamic> data = json.decode(cleanJson);
        return data;
      }
    } catch (e) {
      debugPrint("Gemini Analysis error: $e");
    }
    return null;
  }
}
