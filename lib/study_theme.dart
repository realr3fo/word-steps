import 'package:flutter/material.dart';

ThemeData studyTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF245B48),
    brightness: brightness,
    primary: dark ? const Color(0xFF9CD6B4) : const Color(0xFF245B48),
    onPrimary: dark ? const Color(0xFF123525) : Colors.white,
    surface: dark ? const Color(0xFF131C18) : const Color(0xFFFAF8F1),
    onSurface: dark ? const Color(0xFFE5EEE8) : const Color(0xFF223A30),
    surfaceContainerHigh: dark
        ? const Color(0xFF202F27)
        : const Color(0xFFE9EFE6),
    outlineVariant: dark ? const Color(0xFF3B5146) : const Color(0xFFD0DBCF),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: true,
      elevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}
