// Keep the bundled Material library for compatibility with Flutter 3.x.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

abstract final class AppTheme {
  static ThemeData get light {
    const blue = Color(0xFF2563EB);
    const border = Color(0xFFCBD5E1);
    final colors = ColorScheme.fromSeed(
      seedColor: blue,
    ).copyWith(primary: blue, onPrimary: Colors.white, surface: Colors.white);
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF8FAFC),
        foregroundColor: Color(0xFF0F172A),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
      ),
    );
  }
}
