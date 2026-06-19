import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/food_provider.dart';
import '../models/food_entry.dart';
import 'settings_screen.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key});

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _foodNameController = TextEditingController();
  final _notesController = TextEditingController();
  
  MealType _selectedMealType = MealType.lunch;
  
  // List of items being added: Map contains 'file' (XFile) and 'caption' (String)
  final List<Map<String, dynamic>> _items = [];
  bool _isSaving = false;
  bool _isAnalyzing = false;

  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _foodNameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (pickedFile != null) {
        setState(() {
          _items.add({
            'file': pickedFile,
            'caption': 'פריט ${_items.length + 1}',
          });
        });
      }
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  void _removeImage(int index) {
    setState(() {
      _items.removeAt(index);
    });
  }

  void _editCaption(int index) {
    final controller = TextEditingController(text: _items[index]['caption']);
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('כותרת למוצר המזון', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'למשל: סלט מלפפונים, ביצת עין...',
              hintStyle: const TextStyle(color: Color(0xFF475569)),
              filled: true,
              fillColor: const Color(0xFF0F172A),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ביטול', style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  setState(() {
                    _items[index]['caption'] = controller.text.trim();
                  });
                }
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              child: const Text('עדכן כותרת', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runAIAnalysis() async {
    final foodProvider = Provider.of<FoodProvider>(context, listen: false);
    
    if (foodProvider.geminiApiKey == null || foodProvider.geminiApiKey!.isEmpty) {
      // Guide them to set the API Key
      showDialog(
        context: context,
        builder: (context) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            backgroundColor: const Color(0xFF1E293B),
            title: const Text('מפתח Gemini חסר 🔑', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: const Text(
              'כדי ליהנות מזיהוי מאכלים וחישוב ערכים תזונתיים אוטומטי באמצעות בינה מלאכותית, עליכם להזין תחילה מפתח Gemini API חופשי וחינמי של גוגל במסך ההגדרות.',
              style: TextStyle(color: Color(0xFF94A3B8), height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('סגור', style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const SettingsScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                child: const Text('הגדרת מפתח 🔑', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
      return;
    }

    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('אנא צלמו או הוסיפו תמונת אוכל לפחות לפני הפעלת ה-AI 📸'))
      );
      return;
    }

    setState(() {
      _isAnalyzing = true;
    });

    try {
      int totalCalories = 0;
      double totalProtein = 0;
      double totalCarbs = 0;
      double totalFat = 0;
      List<String> identifiedNames = [];
      List<String> detailsNotes = [];

      for (int i = 0; i < _items.length; i++) {
        final Map<String, dynamic> item = _items[i];
        final XFile file = item['file'] as XFile;

        final result = await foodProvider.analyzeFoodImage(file);
        if (result != null) {
          final String name = result['name'] ?? 'מאכל מזוהה';
          final int cal = result['calories'] ?? 0;
          final double prot = (result['protein'] ?? 0).toDouble();
          final double carb = (result['carbs'] ?? 0).toDouble();
          final double fat = (result['fat'] ?? 0).toDouble();
          final String desc = result['description'] ?? '';

          setState(() {
            _items[i]['caption'] = name;
          });

          identifiedNames.add(name);
          totalCalories += cal;
          totalProtein += prot;
          totalCarbs += carb;
          totalFat += fat;

          detailsNotes.add('• **$name**: $cal קק״ל (חלבון: ${prot}ג, פחמימות: ${carb}ג, שומן: ${fat}ג) - $desc');
        }
      }

      if (identifiedNames.isNotEmpty) {
        // Auto populate main food name
        _foodNameController.text = identifiedNames.join(', ');

        // Auto populate notes with full nutritional breakdown
        final buffer = StringBuffer();
        buffer.writeln('📊 הערכת ערכים תזונתיים באמצעות AI:');
        buffer.writeln('🔥 סה״כ קלוריות: $totalCalories קק״ל');
        buffer.writeln('💪 חלבונים: ${totalProtein.toStringAsFixed(1)} גרם');
        buffer.writeln('🌾 פחמימות: ${totalCarbs.toStringAsFixed(1)} גרם');
        buffer.writeln('🥑 שומנים: ${totalFat.toStringAsFixed(1)} גרם');
        buffer.writeln();
        buffer.writeln('🔍 פירוט מוצרים:');
        for (final detail in detailsNotes) {
          buffer.writeln(detail);
        }

        _notesController.text = buffer.toString();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ה-AI זיהה את המאכלים וחישב את הערכים בהצלחה! 🪄🍎'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Analysis error: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  Future<void> _saveForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    final provider = Provider.of<FoodProvider>(context, listen: false);
    
    try {
      await provider.addEntry(
        foodName: _foodNameController.text.trim(),
        mealType: _selectedMealType,
        itemsToSave: _items,
        notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('הארוחה תועדה בהצלחה! 🍎📸'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      debugPrint("Error saving food entry: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('שגיאה בשמירת הארוחה. אנא נסו שוב.'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(
          title: const Text('📸 תיעוד ארוחה חדשה', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF1F5F9))),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: SafeArea(
          child: _isSaving
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
              : SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(20.0),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Multiple images section
                        const Text('תמונות מוצרי המזון בארוחה 📸', style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        const Text('לחצו על תמונה כדי לערוך את שם מוצר המזון הספציפי', style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                        const SizedBox(height: 12),
                        _buildImagesSection(),
                        const SizedBox(height: 16),

                        // Magic AI Button
                        _buildAIButton(),
                        const SizedBox(height: 24),

                        // Food Name text field
                        const Text('מה אכלנו? 🍽️', style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _foodNameController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'למשל: סלט חזה עוף בריא, פסטה ברוטב עגבניות...',
                            hintStyle: const TextStyle(color: Color(0xFF475569)),
                            filled: true,
                            fillColor: const Color(0xFF1E293B),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'אנא הכניסו את שם המזון/הארוחה';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 24),

                        // Meal Type Segment Selector
                        const Text('סוג הארוחה ⏱️', style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        _buildMealTypeSelector(),
                        const SizedBox(height: 24),

                        // Notes text field
                        const Text('הערות / ערכים תזונתיים 📝', style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _notesController,
                          maxLines: 6,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'תוכלו להוסיף הערות ידנית, או להשתמש בלחצן ה-AI למעלה כדי לחשב קלוריות וערכים באופן אוטומטי!',
                            hintStyle: const TextStyle(color: Color(0xFF475569)),
                            filled: true,
                            fillColor: const Color(0xFF1E293B),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                        ),
                        const SizedBox(height: 36),

                        // Save Button
                        ElevatedButton(
                          onPressed: _isAnalyzing ? null : _saveForm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            elevation: 5,
                          ),
                          child: const Text(
                            'שמירת הארוחה ביומן 💾',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildAIButton() {
    return _isAnalyzing
        ? Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: const Color(0xFF10B981), width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFF10B981), strokeWidth: 2)),
                SizedBox(width: 12),
                Text(
                  'ה-AI מנתח ומזהה את האוכל... 🧠⏳',
                  style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                ),
              ],
            ),
          )
        : InkWell(
            onTap: _runAIAnalysis,
            borderRadius: BorderRadius.circular(15),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.psychology, color: Colors.white, size: 24),
                  SizedBox(width: 8),
                  Text(
                    'ניתוח חכם וזיהוי אוטומטי באמצעות AI 🪄',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
            ),
          );
  }

  Widget _buildImagesSection() {
    return SizedBox(
      height: 150,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _items.length + 1,
        itemBuilder: (context, index) {
          if (index == _items.length) {
            // "Add Another Image" button card at the end
            return GestureDetector(
              onTap: () => _showImageSourceBottomSheet(),
              child: Container(
                width: 120,
                margin: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFF10B981), width: 1.5, style: BorderStyle.solid),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.add_a_photo, color: Color(0xFF10B981), size: 32),
                    SizedBox(height: 8),
                    Text('הוסף מוצר 📸', style: TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            );
          }

          final item = _items[index];
          final XFile imageFile = item['file'] as XFile;
          final String caption = item['caption'] as String;

          return Stack(
            children: [
              GestureDetector(
                onTap: () => _editCaption(index),
                child: Container(
                  width: 120,
                  margin: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0xFF334155), width: 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: kIsWeb
                        ? Image.network(imageFile.path, fit: BoxFit.cover)
                        : Image.file(File(imageFile.path), fit: BoxFit.cover),
                  ),
                ),
              ),
              // Delete badge overlay
              Positioned(
                top: 4,
                left: 16,
                child: GestureDetector(
                  onTap: () => _removeImage(index),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close, color: Colors.white, size: 14),
                  ),
                ),
              ),
              // Caption label overlay (bottom)
              Positioned(
                bottom: 8,
                left: 16,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showImageSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFF10B981)),
                title: const Text('צלם מוצר במצלמה 📸', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Color(0xFF38BDF8)),
                title: const Text('בחר תמונה מגלריה 🖼️', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMealTypeSelector() {
    final types = [
      {'type': MealType.breakfast, 'label': '🍳 בוקר'},
      {'type': MealType.lunch, 'label': '🍲 צהריים'},
      {'type': MealType.dinner, 'label': '🥗 ערב'},
      {'type': MealType.snack, 'label': '🍎 ביניים'},
    ];

    return Row(
      children: types.map((item) {
        final isSelected = _selectedMealType == item['type'];
        return Expanded(
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedMealType = item['type'] as MealType;
              });
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF10B981) : const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? const Color(0xFF10B981) : const Color(0xFF334155),
                  width: 1.5,
                ),
              ),
              child: Text(
                item['label'] as String,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
