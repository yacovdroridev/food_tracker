import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/models/food_entry.dart';
import 'package:food_tracker/services/report_excel_service.dart';

void main() {
  group('ReportExcelService', () {
    final entries = [
      FoodEntry(
        id: '1',
        dateTime: DateTime(2026, 6, 18, 8, 30),
        foodName: 'חביתה וסלט',
        items: [FoodItem(imagePath: '/tmp/omelet.jpg', caption: 'חביתה')],
        mealType: MealType.breakfast,
        notes: 'בוקר טוב',
      ),
      FoodEntry(
        id: '2',
        dateTime: DateTime(2026, 6, 20, 13, 5),
        foodName: 'עוף ואורז',
        items: [
          FoodItem(imagePath: '/tmp/chicken.jpg', caption: 'עוף'),
          FoodItem(imagePath: '/tmp/rice.jpg', caption: 'אורז'),
        ],
        mealType: MealType.lunch,
        notes: 'ארוחה גדולה',
      ),
      FoodEntry(
        id: '3',
        dateTime: DateTime(2026, 5, 30, 20, 15),
        foodName: 'מרק',
        items: const [],
        mealType: MealType.dinner,
      ),
    ];

    test(
      'filters weekly reports from Sunday to Saturday around selected date',
      () {
        final reportEntries = ReportExcelService.filterEntries(
          entries: entries,
          period: ReportPeriod.weekly,
          now: DateTime(2026, 6, 20),
        );

        expect(reportEntries.map((entry) => entry.id), ['2', '1']);
      },
    );

    test('filters monthly reports by selected month', () {
      final reportEntries = ReportExcelService.filterEntries(
        entries: entries,
        period: ReportPeriod.monthly,
        now: DateTime(2026, 6, 21),
      );

      expect(reportEntries.map((entry) => entry.id), ['2', '1']);
    });

    test('general report includes all entries in newest first order', () {
      final reportEntries = ReportExcelService.filterEntries(
        entries: entries,
        period: ReportPeriod.all,
        now: DateTime(2026, 6, 21),
      );

      expect(reportEntries.map((entry) => entry.id), ['2', '1', '3']);
    });

    test('builds a valid xlsx workbook with summary and entry rows', () {
      final Uint8List bytes = ReportExcelService.buildWorkbook(
        entries: entries.take(2).toList(),
        period: ReportPeriod.monthly,
        now: DateTime(2026, 6, 21),
      );

      final workbook = Excel.decodeBytes(bytes);
      final sheet = workbook['דוח תזונה'];

      expect(bytes.length, greaterThan(0));
      expect(_cell(sheet, 0, 0), 'דוח תזונה - חודשי');
      expect(_cell(sheet, 2, 0), 'סה״כ ארוחות');
      expect(_cell(sheet, 2, 1), 2);
      expect(_cell(sheet, 7, 0), 'תאריך');
      expect(_cell(sheet, 8, 0), '20/06/2026');
      expect(_cell(sheet, 8, 2), 'צהריים');
      expect(_cell(sheet, 8, 3), 'עוף ואורז');
      expect(_cell(sheet, 8, 4), 'עוף, אורז');
    });
  });
}

Object? _cell(Sheet sheet, int row, int col) {
  final value = sheet
      .cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row))
      .value;
  return switch (value) {
    null => null,
    TextCellValue() => value.value.text,
    IntCellValue() => value.value,
    DoubleCellValue() => value.value,
    BoolCellValue() => value.value,
    DateCellValue() => value.asDateTimeLocal(),
    FormulaCellValue() => value.formula,
    TimeCellValue() => value.toString(),
    DateTimeCellValue() => value.toString(),
  };
}
