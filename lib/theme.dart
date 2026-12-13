import 'package:flutter/material.dart';

/// Cinematic color theme: Deep indigo, teal, gold with glassmorphism effects.
class AppColors {
  // Primary gradient stops
  static const deepIndigo = Color(0xFF2A0710);      // dark base
  static const indigo = Color(0xFF5A0F25);          // primary dark
  static const teal = Color(0xFF9B1B3D);            // vibrant accent
  static const tealLight = Color(0xFFD6657F);       // light accent
  static const gold = Color(0xFFFFB84D);            // warm accent
  static const goldAccent = Color(0xFFFFA500);      // deep gold

  // Indian cultural colors
  static const saffron = Color(0xFFFF9933);         // Indian flag color
  static const indianGreen = Color(0xFF138808);     // Indian flag green
  static const cream = Color(0xFFFFFBF0);           // soft background

  // Glassmorphic surfaces
  static const glassLight = Color(0xFFFFFFFF);      // white glass
  static const glassAccent = Color(0xFF9B1B3D);     // teal glass

  // Semantic colors
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const info = Color(0xFF3B82F6);

  // Text colors
  static const textPrimary = Color(0xFF2A0710);
  static const textSecondary = Color(0xFF64748B);
  static const textOnGlass = Color(0xFFFFFFFF);

  // Backgrounds
  static const bgDark = Color(0xFF2A0710);
  static const bgLight = Color(0xFFFDF8F6);

  // Backward compatibility with old theme names
  static const navy = Color(0xFF5A0F25);   // deep sky
  static const navy2 = Color(0xFF800020);  // sky 700
  static const tealSoft = Color(0xFFFBE9EC); // sky 100
  static const muted = Color(0xFF516170);
  static const line = Color(0xFFEBD9DD);
  static const bg = Color(0xFFFDF6F7);     // sky 50 background
  static const teal2 = Color(0xFFC2415F);
  static const goldSoft = Color(0xFFFEF3C7);
}

/// Gradient definitions for cinematic effects
class AppGradients {
  static const heroGradient = LinearGradient(
    colors: [
      AppColors.deepIndigo,
      AppColors.indigo,
      Color(0xFF800020),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accentGradient = LinearGradient(
    colors: [AppColors.teal, AppColors.tealLight, AppColors.gold],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const indianGradient = LinearGradient(
    colors: [AppColors.saffron, Colors.white, AppColors.indianGreen],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const glassGradient = LinearGradient(
    colors: [
      Color(0x80FFFFFF),
      Color(0x40FFFFFF),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Typography definitions
class AppTypography {
  static const heroTitle = TextStyle(
    fontSize: 56,
    fontWeight: FontWeight.w900,
    color: Colors.white,
    height: 1.2,
    letterSpacing: -1,
  );

  static const heroSubtitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    height: 1.4,
  );

  static const cardTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.textPrimary,
  );

  static const cardSubtitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static const featureTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const featureBody = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.5,
  );

  static const hindi = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.saffron,
    letterSpacing: 0.5,
  );
}

ButtonStyle _compactButton() => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
  textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
  shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
  visualDensity: VisualDensity.compact,
);

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.teal,
      primary: AppColors.teal,
      secondary: AppColors.gold,
      surface: Colors.white,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: AppColors.bgLight,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: AppColors.teal,
      height: 68,
    ),
    filledButtonTheme: FilledButtonThemeData(style: _compactButton()),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _compactButton()),
    textButtonTheme: TextButtonThemeData(style: _compactButton()),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glassLight,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.teal, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.teal, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
  );
}
