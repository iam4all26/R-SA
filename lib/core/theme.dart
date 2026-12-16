import 'package:flutter/material.dart';

/// Recordly Super Admin purple.
const Color kSaPurple = Color(0xFF5B3BCA);
const Color kSaPurple2 = Color(0xFF7A5BE0);
const Color kBrandBlue = Color(0xFF1E6BFF);
const LinearGradient kSaGradient = LinearGradient(colors: [kSaPurple, kSaPurple2], begin: Alignment.centerLeft, end: Alignment.centerRight);

/// Colours for icon chips and status badges (same set used across the screens).
const List<Color> kAccents = [
  Color(0xFF5B3BCA),
  Color(0xFF1E9E6A),
  Color(0xFFE8890C),
  Color(0xFFD64B7A),
  Color(0xFF2F6FDB),
  Color(0xFF0E9AA7),
];
Color accentAt(int i) => kAccents[i % kAccents.length];

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: kSaPurple, brightness: brightness).copyWith(
    primary: brightness == Brightness.light ? kSaPurple : const Color(0xFFB7A5FF),
    secondaryContainer: brightness == Brightness.light ? const Color(0xFFECE8FA) : null,
  );
  final light = brightness == Brightness.light;
  final page = light ? const Color(0xFFF7F8FE) : scheme.surface;
  final cardColor = light ? Colors.white : scheme.surfaceContainerHighest.withValues(alpha: 0.5);
  final border = scheme.outlineVariant.withValues(alpha: light ? 0.6 : 0.4);

  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Poppins',
    colorScheme: scheme,
    scaffoldBackgroundColor: page,
    // Every icon in the app is purple unless the screen sets its own colour (white on purple headers, red for delete, etc.).
    iconTheme: IconThemeData(color: scheme.primary),
    listTileTheme: ListTileThemeData(iconColor: scheme.primary),
    expansionTileTheme: ExpansionTileThemeData(iconColor: scheme.primary, collapsedIconColor: scheme.primary),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: scheme.primary)),
    appBarTheme: AppBarTheme(
      iconTheme: IconThemeData(color: scheme.primary),
      actionsIconTheme: IconThemeData(color: scheme.primary),
      centerTitle: false,
      backgroundColor: page,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: 'Poppins', fontSize: 17, fontWeight: FontWeight.w500, color: scheme.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: light ? Colors.white : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      // Icons inside every field (left and right) are purple, like Create School.
      prefixIconColor: WidgetStateColor.resolveWith((st) => st.contains(WidgetState.disabled) ? scheme.onSurface.withValues(alpha: 0.38) : scheme.primary),
      suffixIconColor: WidgetStateColor.resolveWith((st) => st.contains(WidgetState.disabled) ? scheme.onSurface.withValues(alpha: 0.38) : scheme.primary),
      border: field(border),
      enabledBorder: field(border),
      focusedBorder: field(scheme.primary, 1.8),
      errorBorder: field(scheme.error),
      focusedErrorBorder: field(scheme.error, 1.8),
    ),
    // No tick marks on selected tabs/chips anywhere in the app - the highlighted colour shows what is active.
    chipTheme: const ChipThemeData(showCheckmark: false),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
    }),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        // purple with white text in light AND dark mode (the dark scheme's primary is a light lavender, whose default text colour is black)
        backgroundColor: kSaPurple,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    dialogTheme: DialogThemeData(backgroundColor: light ? Colors.white : scheme.surfaceContainerHigh, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: border)),
      margin: const EdgeInsets.symmetric(vertical: 5), // every card gets breathing room; no need to wrap cards in padding
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 3,
      backgroundColor: light ? Colors.white : scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return IconThemeData(size: 26, color: scheme.primary);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Poppins',
          fontSize: 12,
          fontWeight: on ? FontWeight.w500 : FontWeight.w400,
          color: on ? scheme.primary : scheme.onSurfaceVariant,
        );
      }),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
  // Poppins is a wide face, so the stock Material sizes look oversized. These are one step smaller throughout the app.
  TextStyle? sz(TextStyle? t, double size) => t?.copyWith(fontSize: size);
  final t = base.textTheme;
  return base.copyWith(
    textTheme: t.copyWith(
      displayLarge: sz(t.displayLarge, 40),
      displayMedium: sz(t.displayMedium, 34),
      displaySmall: sz(t.displaySmall, 28),
      headlineLarge: sz(t.headlineLarge, 25),
      headlineMedium: sz(t.headlineMedium, 22),
      headlineSmall: sz(t.headlineSmall, 19),
      titleLarge: sz(t.titleLarge, 17),
      titleMedium: sz(t.titleMedium, 14.5),
      titleSmall: sz(t.titleSmall, 12.5),
      bodyLarge: sz(t.bodyLarge, 14),
      bodyMedium: sz(t.bodyMedium, 12.5),
      bodySmall: sz(t.bodySmall, 11),
      labelLarge: sz(t.labelLarge, 12.5),
      labelMedium: sz(t.labelMedium, 11),
      labelSmall: sz(t.labelSmall, 10),
    ),
  );
}
