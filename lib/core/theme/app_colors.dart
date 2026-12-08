import 'package:material_ui/material_ui.dart';

/// Palet warna resmi UsahaFlow (Material Design 3).
abstract final class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF059669); // Emerald Green
  static const Color primaryLight = Color(
    0xFF10B981,
  ); // Emerald 500 (Dark mode)
  static const Color primarySoft = Color(0xFFD1FAE5);
  static const Color secondary = Color(0xFF0F172A); // Dark Slate

  // Light Mode Surfaces
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);

  // Dark Mode Surfaces
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkSurfaceVariant = Color(0xFF334155);
  static const Color darkBorder = Color(0xFF334155);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Semantic Colors
  static const Color success = Color(0xFF059669);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF0284C7);
  static const Color simulation = Color(0xFF7C3AED);
}
