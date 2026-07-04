import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart' as intl;

import '../models/food_entry.dart';

enum ReportPeriod { weekly, monthly, all }

class ReportExcelService {
  static const String sheetName = 'דוח תזונה';

  static List<FoodEntry> filterEntries({
    required List<FoodEntry> entries,
    required ReportPeriod period,
    DateTime? now,
  }) {
    final referenceDate = now ?? DateTime.now();
    final filtered = entries.where((entry) {
      return switch (period) {
        ReportPeriod.weekly => _isInCurrentWeek(entry.dateTime, referenceDate),
        ReportPeriod.monthly =>
          entry.dateTime.year == referenceDate.year &&
              entry.dateTime.month == referenceDate.month,
        ReportPeriod.all => true,
      };
    }).toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    return filtered;
  }

  static Uint8List buildWorkbook({
    required List<FoodEntry> entries,
    required ReportPeriod period,
    DateTime? now,
  }) {
    final reportEntries = entries.toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final referenceDate = now ?? DateTime.now();
    final excel = Excel.createExcel();
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    sheet.appendRow([TextCellValue('דוח תזונה - ${periodLabel(period)}')]);
    sheet.appendRow([
      TextCellValue('נוצר בתאריך'),
      TextCellValue(_dateTimeFormat.format(referenceDate)),
    ]);
    sheet.appendRow([
      TextCellValue('סה״כ ארוחות'),
      IntCellValue(reportEntries.length),
    ]);
    sheet.appendRow([
      TextCellValue('ארוחת בוקר'),
      IntCellValue(_count(reportEntries, MealType.breakfast)),
    ]);
    sheet.appendRow([
      TextCellValue('ארוחת צהריים'),
      IntCellValue(_count(reportEntries, MealType.lunch)),
    ]);
    sheet.appendRow([
      TextCellValue('ארוחת ערב'),
      IntCellValue(_count(reportEntries, MealType.dinner)),
    ]);
    sheet.appendRow([
      TextCellValue('ביניים'),
      IntCellValue(_count(reportEntries, MealType.snack)),
    ]);

    sheet.appendRow([
      TextCellValue('תאריך'),
      TextCellValue('שעה'),
      TextCellValue('סוג ארוחה'),
      TextCellValue('שם/תיאור הארוחה'),
      TextCellValue('פריטים בתמונות'),
      TextCellValue('הערות'),
      TextCellValue('מספר תמונות'),
    ]);

    for (final entry in reportEntries) {
      sheet.appendRow([
        TextCellValue(_dateFormat.format(entry.dateTime)),
        TextCellValue(_timeFormat.format(entry.dateTime)),
        TextCellValue(mealTypeLabel(entry.mealType)),
        TextCellValue(entry.foodName),
        TextCellValue(
          entry.items
              .map((item) => item.caption)
              .where((caption) => caption.trim().isNotEmpty)
              .join(', '),
        ),
        TextCellValue(entry.notes ?? ''),
        IntCellValue(entry.items.length),
      ]);
    }

    for (var col = 0; col < 7; col++) {
      sheet.setColumnWidth(col, switch (col) {
        0 => 14,
        1 => 10,
        2 => 14,
        3 => 28,
        4 => 32,
        5 => 42,
        _ => 12,
      });
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('יצירת קובץ Excel נכשלה');
    }
    return Uint8List.fromList(encoded);
  }

  static String buildFileName({required ReportPeriod period, DateTime? now}) {
    final referenceDate = now ?? DateTime.now();
    final suffix = switch (period) {
      ReportPeriod.weekly =>
        'weekly_${_fileDateFormat.format(_weekStart(referenceDate))}',
      ReportPeriod.monthly =>
        'monthly_${intl.DateFormat('yyyy_MM').format(referenceDate)}',
      ReportPeriod.all => 'all_${_fileDateFormat.format(referenceDate)}',
    };
    return 'food_tracker_report_$suffix.xlsx';
  }

  static String periodLabel(ReportPeriod period) {
    return switch (period) {
      ReportPeriod.weekly => 'שבועי',
      ReportPeriod.monthly => 'חודשי',
      ReportPeriod.all => 'כללי',
    };
  }

  static String mealTypeLabel(MealType mealType) {
    return switch (mealType) {
      MealType.breakfast => 'בוקר',
      MealType.lunch => 'צהריים',
      MealType.dinner => 'ערב',
      MealType.snack => 'ביניים',
    };
  }

  static bool _isInCurrentWeek(DateTime date, DateTime referenceDate) {
    final start = _weekStart(referenceDate);
    final end = start.add(const Duration(days: 7));
    return !date.isBefore(start) && date.isBefore(end);
  }

  static DateTime _weekStart(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    return startOfDay.subtract(Duration(days: date.weekday % 7));
  }

  static int _count(List<FoodEntry> entries, MealType mealType) {
    return entries.where((entry) => entry.mealType == mealType).length;
  }

  static final _dateFormat = intl.DateFormat('dd/MM/yyyy');
  static final _timeFormat = intl.DateFormat('HH:mm');
  static final _dateTimeFormat = intl.DateFormat('dd/MM/yyyy HH:mm');
  static final _fileDateFormat = intl.DateFormat('yyyy_MM_dd');
}
