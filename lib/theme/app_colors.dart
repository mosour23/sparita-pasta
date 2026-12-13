import 'package:flutter/material.dart';

/// Single source of truth for the client's brand palette.
/// Every screen and widget should reference these constants instead of
/// hardcoding hex values, so a future rebrand only touches this file.
class AppColors {
  AppColors._();

  /// Sparita primary brand red: #C73424.
  static const Color primary = Color(0xFFC73424);

  /// Sparita secondary wine accent: #682732.
  static const Color secondary = Color(0xFF682732);

  /// Sparita warm background: #FAF8F4.
  static const Color background = Color(0xFFFAF8F4);

  /// Sparita text color: #2A1D22.
  static const Color textPrimary = Color(0xFF2A1D22);

  /// Sparita subtle element color: #D29779.
  static const Color subtle = Color(0xFFD29779);

  /// Warm "paper" tones from the brand swatch (figma-colors.json).
  static const Color surfaceMuted = Color(0xFFF3EEE7);
  static const Color outline = Color(0xFFEDE7DE);

  /// Secondary text from the brand swatch (#69595E). Passes WCAG AA on
  /// both white and the warm background, unlike the old 60% opacity text.
  static const Color textMuted = Color(0xFF69595E);

  /// Derived tones kept here (not hardcoded elsewhere) for consistency.
  static const Color cardSurface = Colors.white;
  static const Color success = Color(0xFF3F7A4E);
  static const Color warning = Color(0xFFB7791F);
}
