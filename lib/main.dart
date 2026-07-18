import 'package:flutter/material.dart';

import 'screens/focus_guard_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FocusGuardApp());
}

class FocusGuardApp extends StatelessWidget {
  const FocusGuardApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF7C3AED);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FocusGuard',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF090D18),
        cardTheme: const CardThemeData(color: Color(0xFF121827), elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF151C2D),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const FocusGuardShell(),
    );
  }
}
