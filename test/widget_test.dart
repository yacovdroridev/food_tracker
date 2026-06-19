import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/main.dart';

void main() {
  testWidgets('Food Tracker app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const FoodTrackerApp());

    // Verify that the main title exists.
    expect(find.text('🍎 יומן התזונה שלי'), findsOneWidget);
  });
}
