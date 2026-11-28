import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class JarvisTheme {
  static const presets = <String, Color>{
    'سماوي': Color(0xFF48C7E8),
    'زمردي': Color(0xFF4DD4A7),
    'بنفسجي': Color(0xFFB29AFF),
  };

  static final ValueNotifier<Color> accent = ValueNotifier(presets.values.first);

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt('jarvis_accent');
    if (saved != null) accent.value = Color(saved);
  }

  static Future<void> setAccent(Color color) async {
    accent.value = color;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('jarvis_accent', color.toARGB32());
  }

  static ThemeData build(Color accentColor) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accentColor,
      brightness: Brightness.dark,
      surface: const Color(0xFF121A22),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFF080D12),
      cardTheme: CardThemeData(
        color: const Color(0xFF111922),
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.055)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF080D12),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF0D141B),
        indicatorColor: accentColor.withValues(alpha: 0.19),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF111922),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.07))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: accentColor, width: 1.3)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
