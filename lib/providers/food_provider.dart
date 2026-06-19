import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path/path.dart' as p;
import '../models/food_entry.dart';

class FoodProvider extends ChangeNotifier {
  List<FoodEntry> _entries = [];
  String _timerTime = "20:00"; // Default reminder time
  String? _reminderTime;
  bool _isLoading = true;

  List<FoodEntry> get entries => _entries;
  String get quietSoundVolume => _timerTime;
  String? get reminderTime => _reminderTime;
  bool get isLoading => _isLoading;

  FoodProvider() {
    _loadEntries();
  }

  // Load saved entries from SharedPreferences
  Future<void> _loadEntries() async {
    _isLoading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? reminder = prefs.getString('reminder_time');
      if (reminder != null) {
        _reminderTime = reminder;
      }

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

  // Add a new food entry with multiple images
  Future<void> addEntry({
    required String foodName,
    required MealType mealType,
    required List<XFile> imageFiles,
    String? notes,
  }) async {
    List<String> savedImagePaths = [];

    for (int i = 0; i < imageFiles.length; i++) {
      final imageFile = imageFiles[i];
      try {
        if (kIsWeb) {
          // On Web, read image bytes and save as base64 data URL
          final bytes = await imageFile.readAsBytes();
          savedImagePaths.add('data:image/png;base64,${base64Encode(bytes)}');
        } else {
          // On Mobile/Desktop, copy file to App Documents directory
          final appDir = await getApplicationDocumentsDirectory();
          final uniqueSuffix = '${DateTime.now().millisecondsSinceEpoch}_$i';
          final fileName = 'food_$uniqueSuffix${p.extension(imageFile.path)}';
          final localFile = File(p.join(appDir.path, fileName));
          
          final bytes = await imageFile.readAsBytes();
          await localFile.writeAsBytes(bytes);
          savedImagePaths.add(localFile.path);
        }
      } catch (e) {
        debugPrint("Error saving food image #$i: $e");
      }
    }

    final newEntry = FoodEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateTime: DateTime.now(),
      foodName: foodName,
      imagePaths: savedImagePaths,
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
        for (final path in entry.imagePaths) {
          try {
            final file = File(path);
            if (await file.exists()) {
              await file.delete();
            }
          } catch (e) {
            debugPrint("Error deleting local image file ($path): $e");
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
}
