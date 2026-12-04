import 'package:flutter/material.dart';

/// Exact design tokens synchronized with `design.md` (Penpot 01 · Design System).
abstract final class AppColors {
  // Brand
  static const Color brandPrimary = Color(0xFF2D1B12);
  static const Color brandAccent = Color(0xFFB85023);
  static const Color brandAccentSoft = Color(0xFFFBF0EA);

  // Surfaces & Backgrounds
  static const Color bgCanvas = Color(0xFFF6F5F2);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1EFEA);
  static const Color surfaceHover = Color(0xFFFAF9F7);

  // Borders
  static const Color border = Color(0xFFE5E2DC);
  static const Color borderStrong = Color(0xFFD2CEC6);

  // Typography
  static const Color textPrimary = Color(0xFF1A1715);
  static const Color textSecondary = Color(0xFF645E59);
  static const Color textMuted = Color(0xFF968F89);

  // Order Mode: Online
  static const Color online = Color(0xFF0D6E6E);
  static const Color onlineSoft = Color(0xFFE9F6F5);

  // Semantic
  static const Color success = Color(0xFF18794E);
  static const Color successSoft = Color(0xFFEBF7F1);
  static const Color warning = Color(0xFFA65F00);
  static const Color warningSoft = Color(0xFFFEF5E7);
  static const Color danger = Color(0xFFC62F2F);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color info = Color(0xFF1D58C7);
  static const Color infoSoft = Color(0xFFEDF3FE);
}
