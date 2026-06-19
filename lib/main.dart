import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/food_provider.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FoodTrackerApp());
}

class FoodTrackerApp extends StatelessWidget {
  const FoodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => FoodProvider(),
      child: MaterialApp(
        title: 'יומן תזונה',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          primaryColor: const Color(0xFF10B981), // Beautiful Emerald green
          scaffoldBackgroundColor: const Color(0xFF0F172A),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF10B981),
            secondary: Color(0xFF38BDF8),
            surface: Color(0xFF1E293B),
          ),
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontFamily: 'system-ui'),
            bodyMedium: TextStyle(fontFamily: 'system-ui'),
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
