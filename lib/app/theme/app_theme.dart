import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF09090B);
  static const Color surfaceContainerLow = Color(0xFF121212);
  static const Color surfaceContainerHigh = Color(0xFF18181B);
  static const Color surfaceContainerHighest = Color(0xFF27272A);
  static const Color onSurface = Color(0xFFFAFAFA);
  static const Color onSurfaceVariant = Color(0xFFA1A1AA);
  static const Color atomicOrange = Color(0xFFFF8C00);
  static const Color secondary = Color(0xFFFF7441);

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: base.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: atomicOrange,
        secondary: secondary,
        surface: surfaceContainerLow,
        onSurface: onSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0x88000000),
        foregroundColor: onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: const CardThemeData(
        color: surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        isDense: true,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: onSurface,
        displayColor: onSurface,
      ),
    );
  }
}
