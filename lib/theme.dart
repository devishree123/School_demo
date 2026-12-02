import 'package:flutter/material.dart';

/// Sky blue colour theme.
class AppColors {
  static const navy = Color(0xFF0C4A6E);   // deep sky (headers, dark cards)
  static const navy2 = Color(0xFF0369A1);  // sky 700
  static const teal = Color(0xFF0EA5E9);   // sky 500 (main accent)
  static const teal2 = Color(0xFF38BDF8);  // sky 400
  static const tealSoft = Color(0xFFE0F2FE); // sky 100
  static const gold = Color(0xFFF59E0B);   // amber, used for "late" and highlights
  static const goldSoft = Color(0xFFFEF3C7);
  static const muted = Color(0xFF516170);
  static const line = Color(0xFFDCE8F2);
  static const bg = Color(0xFFF0F9FF);     // sky 50 background
  static const danger = Color(0xFFDC2626);
}

ButtonStyle _compactButton() => ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
      visualDensity: VisualDensity.compact,
    );

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      primary: AppColors.teal,
      secondary: AppColors.navy2,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: AppColors.tealSoft,
      height: 64,
    ),
    // Smaller, consistent buttons everywhere
    filledButtonTheme: FilledButtonThemeData(style: _compactButton()),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _compactButton()),
    textButtonTheme: TextButtonThemeData(style: _compactButton()),
  );
}
