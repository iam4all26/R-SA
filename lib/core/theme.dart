import 'package:flutter/material.dart';

/// Recordly Super Admin purple.
const Color kSaPurple = Color(0xFF5B2BD8);
const Color kSaPurple2 = Color(0xFF7C3AED);
const Color kBrandBlue = Color(0xFF1E6BFF);
const LinearGradient kSaGradient = LinearGradient(colors: [kSaPurple, kSaPurple2], begin: Alignment.centerLeft, end: Alignment.centerRight);

/// Colours for icon chips and status badges (same set used across the screens).
const List<Color> kAccents = [
  Color(0xFF5B2BD8),
  Color(0xFF1E9E6A),
  Color(0xFFE8890C),
  Color(0xFFD64B7A),
  Color(0xFF2F6FDB),
  Color(0xFF0E9AA7),
];
Color accentAt(int i) => kAccents[i % kAccents.length];

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: kSaPurple, brightness: brightness);
  final light = brightness == Brightness.light;
  final page = light ? const Color(0xFFFAF9FF) : scheme.surface;
  final cardColor = light ? Colors.white : scheme.surfaceContainerHighest.withValues(alpha: 0.5);
  final border = scheme.outlineVariant.withValues(alpha: light ? 0.6 : 0.4);

  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: page,
    appBarTheme: AppBarTheme(
      centerTitle: false,
      backgroundColor: page,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: field(border),
      enabledBorder: field(border),
      focusedBorder: field(scheme.primary, 1.8),
      errorBorder: field(scheme.error),
      focusedErrorBorder: field(scheme.error, 1.8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border)),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 3,
      backgroundColor: light ? Colors.white : scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return IconThemeData(size: 26, color: on ? scheme.primary : scheme.onSurfaceVariant);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on ? scheme.primary : scheme.onSurfaceVariant,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}
