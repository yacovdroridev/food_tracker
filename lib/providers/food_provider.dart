import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../models/food_entry.dart';

class FoodProvider with ChangeNotifier {
  List<FoodEntry> _entries = [];
  bool _isLoading = true;
  String? _reminderTime; // format: "HH:mm"

  List<FoodEntry> get entries => _entries;
  bool get isLoading => _isLoading;
  String? get reminderTime => _reminderTime;

  FoodProvider() {
    loadData();
  }

  // Load entries and settings from SharedPreferences
  Future<void> loadData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Load Food Entries
      final entriesJson = prefs.getStringList('food_entries') ?? [];
      _entries = entriesJson.map((item) => FoodEntry.fromJson(item)).toList();
      _entries.sort((a, b) => b.dateTime.compareTo(a.dateTime)); // Sort newest first

      // Load Reminder Time
      _reminderTime = prefs.getString('reminder_time') ?? "13:00"; // default 1:00 PM
    } catch (e) {
      debugPrint("Error loading food tracker data: $e");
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

  // Add a new food entry
  Future<void> addEntry({
    required String foodName,
    required MealType mealType,
    XFile? imageFile,
    String? notes,
  }) async {
    String? savedImagePath;

    if (imageFile != null) {
      try {
        if (kIsWeb) {
          // On Web, read image bytes and save as base64 data URL
          final bytes = await imageFile.readAsBytes();
          savedImagePath = 'data:image/png;base64,${base64Encode(bytes)}';
        } else {
          // On Mobile/Desktop, copy file to App Documents directory to persist it permanently
          final appDir = await getApplicationDocumentsDirectory();
          final fileName = 'food_${DateTime.now().millisecondsSinceEpoch}${p.extension(imageFile.path)}';
          final localFile = File(p.join(appDir.path, fileName));
          
          final bytes = await imageFile.readAsBytes();
          await localFile.writeAsBytes(bytes);
          savedImagePath = localFile.path;
        }
      } catch (e) {
        debugPrint("Error saving food image: $e");
      }
    }

    final newEntry = FoodEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      dateTime: DateTime.now(),
      foodName: foodName,
      imagePath: savedImagePath,
      mealType: mealType,
      notes: notes,
    );

    _entries.insert(0, newEntry);
    notifyListeners();
    await _saveEntries();
  }

  // Delete a food entry
  Future<void> deleteEntry(String id) async {
    final index = _entries.indexWhere((item) => item.id == id);
    if (index != -1) {
      final entry = _entries[index];
      
      // Try to delete local image file if on Mobile
      if (!kIsWeb && entry.imagePath != null) {
        try {
          final file = File(entry.imagePath!);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (e) {
          debugPrint("Error deleting local food image file: $e");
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
      // Here you would schedule your native platform notifications
    } catch (e) {
      debugPrint("Error saving reminder time: $e");
    }
  }
}
