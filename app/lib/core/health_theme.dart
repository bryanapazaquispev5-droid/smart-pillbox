import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Apple Human Interface Guidelines palette matching Synapse Health.
abstract final class HealthTheme {
  static const ink = Color(0xFF000000);
  static const inkSoft = Color(0xFF8E8E93);
  static const blue = Color(0xFF007AFF);
  static const cyan = Color(0xFF38BDF8);
  static const sage = Color(0xFFE5E5EA);
  static const mint = Color(0xFFD1D1D6);
  static const coral = Color(0xFFFF9500);
  static const paper = Color(0xFFF2F2F7);
  static const white = Color(0xFFFFFFFF);
  static const line = Color(0xFFE5E5EA);
  static const warning = Color(0xFFFF9500);

  // Semantic iOS colors from Synapse Health
  static const accent = Color(0xFF007AFF);
  static const systemGreen = Color(0xFF34C759);
  static const systemRed = Color(0xFFFF3B30);
  static const systemOrange = Color(0xFFFF9500);
  static const textMuted = Color(0xFF8E8E93);
  static const pillCyan = Color(0xFF38BDF8);

  static ThemeData get data => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: paper,
    colorScheme: const ColorScheme.light(
      primary: accent,
      secondary: accent,
      surface: white,
      surfaceContainerHighest: paper,
    ),
    fontFamily: '.SF Pro Text',
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
      },
    ),
    cupertinoOverrideTheme: const CupertinoThemeData(
      primaryColor: accent,
      scaffoldBackgroundColor: paper,
      barBackgroundColor: white,
      textTheme: CupertinoTextThemeData(
        primaryColor: ink,
        navLargeTitleTextStyle: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          color: ink,
          fontFamily: '.SF Pro Display',
        ),
        navTitleTextStyle: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: ink,
          fontFamily: '.SF Pro Text',
        ),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: accent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
  );
}
