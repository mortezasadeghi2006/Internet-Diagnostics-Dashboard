import 'package:flutter/material.dart';

import '../constants.dart';

/// تم تیره نئونی برنامه؛ از main جدا شده تا قابل نگهداری باشد.
ThemeData buildAppTheme() {
  final base = ThemeData.dark();
  return base.copyWith(
    scaffoldBackgroundColor: kBgColor,
    primaryColor: kCyan,
    cardColor: kCardColor,
    splashFactory: InkRipple.splashFactory,
    textTheme: base.textTheme.apply(fontFamily: 'Vazirmatn'),
    colorScheme: const ColorScheme.dark(
      primary: kCyan,
      secondary: kPink,
      surface: kCardColor,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: kBgColor,
      elevation: 0,
      centerTitle: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0F172A),
      indicatorColor: kCyan.withValues(alpha: 0.18),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Vazirmatn',
          fontSize: 11,
          color: states.contains(WidgetState.selected) ? kCyan : Colors.white54,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.bold
              : FontWeight.normal,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: const Color(0xFF1E293B),
      contentTextStyle: const TextStyle(
        fontFamily: 'Vazirmatn',
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kBgColor,
      hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.white12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kCyan),
      ),
    ),
  );
}
