import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import 'package:http/http.dart' as http;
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

  // Edit an existing entry
  Future<void> updateEntry({
    required String id,
    required String foodName,
    required MealType mealType,
    required List<Map<String, dynamic>> itemsToSave, // keys: 'file' (XFile?) or 'imagePath' (String), 'caption' (String)
    String? notes,
  }) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index == -1) return;
    
    final oldEntry = _entries[index];
    List<FoodItem> savedItems = [];

    for (int i = 0; i < itemsToSave.length; i++) {
      final itemData = itemsToSave[i];
      final caption = itemData['caption'] as String;

      if (itemData['file'] != null) {
        // New image picked
        final file = itemData['file'] as XFile;
        try {
          String savedImagePath;
          if (kIsWeb) {
            final bytes = await file.readAsBytes();
            savedImagePath = 'data:image/png;base64,${base64Encode(bytes)}';
          } else {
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
          debugPrint("Error saving new food image #$i: $e");
        }
      } else if (itemData['imagePath'] != null) {
        // Pre-existing image
        savedItems.add(FoodItem(
          imagePath: itemData['imagePath'] as String,
          caption: caption,
        ));
      }
    }

    // Clean up edited out local files if on Mobile
    if (!kIsWeb) {
      for (final oldItem in oldEntry.items) {
        final stillExists = savedItems.any((newItem) => newItem.imagePath == oldItem.imagePath);
        if (!stillExists) {
          try {
            final file = File(oldItem.imagePath);
            if (await file.exists()) {
              await file.delete();
            }
          } catch (e) {
            debugPrint("Error cleaning up old image file: $e");
          }
        }
      }
    }

    final updatedEntry = FoodEntry(
      id: id,
      dateTime: oldEntry.dateTime, // Keep original timestamp
      foodName: foodName,
      items: savedItems,
      mealType: mealType,
      notes: notes,
    );

    _entries[index] = updatedEntry;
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

  // Analyze image using Gemini AI via REST API (v1) to avoid legacy SDK model resolution issues.
  Future<Map<String, dynamic>?> analyzeFoodImage({XFile? imageFile, String? imagePath}) async {
    if (_geminiApiKey == null || _geminiApiKey!.isEmpty) {
      throw Exception("מפתח API חסר. אנא הגדירו מפתח API תקין בהגדרות.");
    }

    try {
      Uint8List bytes;
      String mimeType = 'image/jpeg';

      if (imageFile != null) {
        bytes = await imageFile.readAsBytes();
        if (imageFile.path.toLowerCase().endsWith('.png')) {
          mimeType = 'image/png';
        } else if (imageFile.path.toLowerCase().endsWith('.webp')) {
          mimeType = 'image/webp';
        }
      } else if (imagePath != null) {
        if (imagePath.startsWith('data:image')) {
          final parts = imagePath.split(',');
          bytes = base64Decode(parts[1]);
          final match = RegExp(r'data:(.*?);').firstMatch(imagePath);
          if (match != null) {
            mimeType = match.group(1) ?? 'image/jpeg';
          }
        } else {
          final file = File(imagePath);
          bytes = await file.readAsBytes();
          if (imagePath.toLowerCase().endsWith('.png')) {
            mimeType = 'image/png';
          } else if (imagePath.toLowerCase().endsWith('.webp')) {
            mimeType = 'image/webp';
          }
        }
      } else {
        return null;
      }

      final prompt = [
        "Analyze the food in this photo. Return a strictly structured JSON in Hebrew. ",
        "JSON structure MUST be exactly: ",
        "{\n",
        "  \"name\": \"Short Hebrew name for this food item (max 3 words)\",\n",
        "  \"calories\": 120,\n",
        "  \"protein\": 5,\n",
        "  \"carbs\": 15,\n",
        "  \"fat\": 4,\n",
        "  \"description\": \"A short description or health tip in Hebrew (1 sentence)\"\n",
        "}"
      ].join();

      final body = jsonEncode({
        "contents": [
          {
            "parts": [
              {"text": prompt},
              {"inline_data": {"mime_type": mimeType, "data": base64Encode(bytes)}}
            ]
          }
        ]
      });

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1/models/gemini-1.5-flash:generateContent?key=${_geminiApiKey!}',
      );

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (response.statusCode != 200) {
        throw Exception('Gemini request failed: ${response.statusCode} ${response.body}');
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final text = (data['candidates'] as List?)?.firstOrNull?['content']?['parts']?.first?['text'] as String?;

      if (text == null) {
        return null;
      }

      String cleanJson = text.trim();
      if (cleanJson.startsWith('```')) {
        cleanJson = cleanJson.replaceFirst(RegExp(r'^```(json)?'), '');
        if (cleanJson.endsWith('```')) {
          cleanJson = cleanJson.substring(0, cleanJson.length - 3);
        }
        cleanJson = cleanJson.trim();
      }

      return json.decode(cleanJson) as Map<String, dynamic>;
    } catch (e) {
      debugPrint("Gemini Analysis error: $e");
      rethrow;
    }
  }
}
