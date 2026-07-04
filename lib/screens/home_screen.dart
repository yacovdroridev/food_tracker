import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' as intl;
import 'package:share_plus/share_plus.dart';
import '../providers/food_provider.dart';
import '../models/food_entry.dart';
import '../services/report_excel_service.dart';
import 'add_food_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedFilter = 'all'; // all, breakfast, lunch, dinner, snack

  @override
  Widget build(BuildContext context) {
    final foodProvider = Provider.of<FoodProvider>(context);
    final entries = _selectedFilter == 'all'
        ? foodProvider.entries
        : foodProvider.entries.where((e) => e.mealType.name == _selectedFilter).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A), // Slate blue-grey
        appBar: AppBar(
          title: const Text(
            '🍎 יומן התזונה שלי',
            style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF1F5F9)),
          ),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.ios_share, color: Color(0xFF38BDF8)),
              onPressed: () => _showReportExportDialog(foodProvider.entries),
              tooltip: 'יצוא דוח Excel',
            ),
            IconButton(
              icon: const Icon(Icons.alarm, color: Color(0xFF10B981)),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SettingsScreen()),
                );
              },
              tooltip: 'הגדרת תזכורות / מפתח AI',
            )
          ],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Summary stats section
              _buildSummaryStats(foodProvider.entries),

              // Filter selector horizontal list
              _buildFilterSelector(),

              // Food Entries list
              Expanded(
                child: foodProvider.isLoading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF10B981)))
                    : entries.isEmpty
                        ? _buildEmptyState()
                        : _buildEntriesList(entries, foodProvider),
              ),
            ],
          ),
        ),
        floatingActionButton: Padding(
          padding: const EdgeInsets.only(bottom: 24.0),
          child: FloatingActionButton.extended(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddFoodScreen()),
              );
            },
            backgroundColor: const Color(0xFF10B981), // Emerald green
            icon: const Icon(Icons.add_a_photo, color: Colors.white),
            label: const Text(
              'תיעוד ארוחה 📸',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showReportExportDialog(List<FoodEntry> entries) async {
    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('אין עדיין ארוחות לייצוא')),
      );
      return;
    }

    final period = await showDialog<ReportPeriod>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('יצוא דוח Excel 📊', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: const Text(
            'בחרו איזה דוח להפיק:',
            style: TextStyle(color: Color(0xFF94A3B8)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ReportPeriod.weekly),
              child: const Text('שבועי', style: TextStyle(color: Color(0xFF38BDF8))),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ReportPeriod.monthly),
              child: const Text('חודשי', style: TextStyle(color: Color(0xFF10B981))),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, ReportPeriod.all),
              child: const Text('כללי', style: TextStyle(color: Color(0xFFF59E0B))),
            ),
          ],
        ),
      ),
    );

    if (period == null) return;
    await _exportExcelReport(entries, period);
  }

  Future<void> _exportExcelReport(List<FoodEntry> entries, ReportPeriod period) async {
    try {
      final reportEntries = ReportExcelService.filterEntries(entries: entries, period: period);
      if (reportEntries.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('אין ארוחות בדוח ${ReportExcelService.periodLabel(period)}')),
        );
        return;
      }

      final bytes = ReportExcelService.buildWorkbook(entries: reportEntries, period: period);
      final fileName = ReportExcelService.buildFileName(period: period);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: fileName,
              mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
          subject: 'דוח תזונה ${ReportExcelService.periodLabel(period)}',
          title: fileName,
          fileNameOverrides: [fileName],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('שגיאה ביצוא הדוח: $e')),
      );
    }
  }

  Widget _buildSummaryStats(List<FoodEntry> allEntries) {
    final today = DateTime.now();
    final todayEntries = allEntries.where((e) =>
        e.dateTime.year == today.year &&
        e.dateTime.month == today.month &&
        e.dateTime.day == today.day).toList();

    FoodEntry? lastMeal;
    if (todayEntries.isNotEmpty) {
      lastMeal = todayEntries.reduce((a, b) => a.dateTime.isAfter(b.dateTime) ? a : b);
    } else if (allEntries.isNotEmpty) {
      lastMeal = allEntries.reduce((a, b) => a.dateTime.isAfter(b.dateTime) ? a : b);
    }

    String timeSinceLastMeal = 'אין ארוחות';
    if (lastMeal != null) {
      final diff = today.difference(lastMeal.dateTime);
      if (diff.isNegative) {
        timeSinceLastMeal = 'עכשיו';
      } else if (diff.inMinutes < 1) {
        timeSinceLastMeal = 'עכשיו';
      } else if (diff.inMinutes < 60) {
        timeSinceLastMeal = '${diff.inMinutes} דק׳';
      } else if (diff.inHours < 24) {
        timeSinceLastMeal = '${diff.inHours} ש׳ ${diff.inMinutes % 60} דק׳';
      } else {
        timeSinceLastMeal = '${diff.inDays} ימים';
      }
    }

    return Container(
      margin: const EdgeInsets.all(16.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF334155), width: 1.5),
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45), width: 1),
            ),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.timer, color: Color(0xFFF59E0B), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'זמן צום / מאז הארוחה האחרונה',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFFBBF24), fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  timeSinceLastMeal,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(child: _buildStatColumn('ארוחות היום', '${todayEntries.length}', Icons.restaurant, const Color(0xFF10B981))),
              Container(width: 1, height: 40, color: const Color(0xFF334155)),
              Expanded(child: _buildStatColumn('סה״כ מתועד', '${allEntries.length}', Icons.history, const Color(0xFF38BDF8))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildFilterSelector() {
    final filters = [
      {'key': 'all', 'label': 'הכל 🍽️'},
      {'key': 'breakfast', 'label': 'בוקר 🍳'},
      {'key': 'lunch', 'label': 'צהריים 🍲'},
      {'key': 'dinner', 'label': 'ערב 🥗'},
      {'key': 'snack', 'label': 'ביניים 🍎'},
    ];

    return Container(
      height: 44,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: filters.length,
        itemBuilder: (context, index) {
          final filter = filters[index];
          final isSelected = _selectedFilter == filter['key'];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: ChoiceChip(
              label: Text(
                filter['label']!,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF94A3B8),
                  fontWeight: FontWeight.bold,
                ),
              ),
              selected: isSelected,
              selectedColor: const Color(0xFF10B981),
              backgroundColor: const Color(0xFF1E293B),
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedFilter = filter['key']!;
                  });
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.no_photography, size: 64, color: const Color(0xFF475569)),
            const SizedBox(height: 16),
            const Text(
              'אין ארוחות מתועדות עדיין',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'לחצו על כפתור תיעוד הארוחה למטה כדי להתחיל לצלם ולזהות אוכל באמצעות ה-AI!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntriesList(List<FoodEntry> entries, FoodProvider provider) {
    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 84),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return FoodEntryCard(entry: entry, provider: provider);
      },
    );
  }
}

// Custom Stateful Food Entry Card Widget to manage active PageView slide and captions
class FoodEntryCard extends StatefulWidget {
  final FoodEntry entry;
  final FoodProvider provider;

  const FoodEntryCard({
    super.key,
    required this.entry,
    required this.provider,
  });

  @override
  State<FoodEntryCard> createState() => _FoodEntryCardState();
}

class _FoodEntryCardState extends State<FoodEntryCard> {
  int _activeImageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final provider = widget.provider;
    
    final String timeStr = intl.DateFormat('HH:mm').format(entry.dateTime);
    final String dateStr = intl.DateFormat('dd/MM/yyyy').format(entry.dateTime);

    String mealLabel;
    Color mealColor;
    switch (entry.mealType) {
      case MealType.breakfast:
        mealLabel = '🍳 בוקר';
        mealColor = const Color(0xFFF59E0B);
        break;
      case MealType.lunch:
        mealLabel = '🍲 צהריים';
        mealColor = const Color(0xFF10B981);
        break;
      case MealType.dinner:
        mealLabel = '🥗 ערב';
        mealColor = const Color(0xFF3B82F6);
        break;
      case MealType.snack:
        mealLabel = '🍎 ביניים';
        mealColor = const Color(0xFFEC4899);
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF334155), width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Images Carousel Preview Header (if exists)
            if (entry.items.isNotEmpty)
              SizedBox(
                height: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      itemCount: entry.items.length,
                      physics: const BouncingScrollPhysics(),
                      onPageChanged: (idx) {
                        setState(() {
                          _activeImageIndex = idx;
                        });
                      },
                      itemBuilder: (context, imgIndex) {
                        return _buildFoodImage(entry.items[imgIndex].imagePath);
                      },
                    ),
                    // Gradient overlay for better text contrast
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.6),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.6),
                          ],
                        ),
                      ),
                    ),
                    // Meal type floating badge top right
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: mealColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          mealLabel,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ),
                    // Edit and Delete buttons top left
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AddFoodScreen(existingEntry: entry),
                                ),
                              );
                            },
                            tooltip: 'ערוך ארוחה',
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.white70),
                            onPressed: () => _confirmDelete(entry, provider),
                            tooltip: 'מחק תיעוד',
                          ),
                        ],
                      ),
                    ),
                    // Caption label overlay on bottom center of image
                    Positioned(
                      bottom: 12,
                      left: 12,
                      right: 12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (entry.items[_activeImageIndex].caption.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 1),
                              ),
                              child: Text(
                                entry.items[_activeImageIndex].caption,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFF10B981), fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ),
                          const SizedBox(height: 6),
                          // Carousel pagination tracker indicators
                          if (entry.items.length > 1)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(entry.items.length, (dotIndex) {
                                final isCur = dotIndex == _activeImageIndex;
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  width: isCur ? 16 : 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: isCur ? const Color(0xFF10B981) : Colors.white30,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                );
                              }),
                            ),
                        ],
                      ),
                    ),
                    // Date time footer bottom right
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Text(
                        '$timeStr | $dateStr',
                        style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    // Item index floating overlay bottom left
                    if (entry.items.length > 1)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_activeImageIndex + 1}/${entry.items.length}',
                            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

            // Card Body (Title & Notes)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (entry.items.isEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: mealColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: mealColor, width: 1),
                          ),
                          child: Text(
                            mealLabel,
                            style: TextStyle(color: mealColor, fontWeight: FontWeight.bold, fontSize: 11),
                          ),
                        ),
                        Text(
                          '$timeStr | $dateStr',
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    entry.foodName,
                    style: const TextStyle(color: Color(0xFFF1F5F9), fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (entry.notes != null && entry.notes!.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF334155), width: 1),
                      ),
                      child: Text(
                        entry.notes!,
                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.45),
                      ),
                    ),
                  ],
                  // If no image, show edit and delete buttons in the footer
                  if (entry.items.isEmpty) ...[
                    const Divider(color: Color(0xFF334155), height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => AddFoodScreen(existingEntry: entry),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF38BDF8)),
                          label: const Text('ערוך', style: TextStyle(color: Color(0xFF38BDF8), fontSize: 12)),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmDelete(entry, provider),
                          icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                          label: const Text('מחק', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodImage(String imagePath) {
    if (imagePath.startsWith('data:image')) {
      // It's a base64 encoded image (Web compatible)
      final parts = imagePath.split(',');
      if (parts.length > 1) {
        final bytes = base64Decode(parts[1]);
        return Image.memory(bytes, fit: BoxFit.cover);
      }
    }
    // It's a local file path (Mobile compatible)
    return Image.file(File(imagePath), fit: BoxFit.cover);
  }

  void _confirmDelete(FoodEntry entry, FoodProvider provider) {
    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('מחיקת תיעוד ארוחה', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text('האם אתם בטוחים שברצונכם למחוק את תיעוד הארוחה "${entry.foodName}"?', style: const TextStyle(color: Color(0xFF94A3B8))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ביטול', style: TextStyle(color: Color(0xFF64748B))),
            ),
            ElevatedButton(
              onPressed: () {
                provider.deleteEntry(entry.id);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('תיעוד הארוחה נמחק בהצלחה!'))
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('מחק 🗑️', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
