import 'package:flutter/material.dart';

/// Strict functional color system.
/// One brand color. Status colors used only for semantic meaning.
/// No random gradients. No decorative colors.
class AppColors {
  AppColors._();

  // ── Brand ──────────────────────────────────────────────────────────────────
  /// Primary brand color: deep indigo — the single accent used for active
  /// states, buttons, and primary UI actions.
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryLight = Color(0xFFEEF2FF);
  static const Color primaryDark = Color(0xFF3730A3);
  static const Color primaryContainer = Color(0xFFE0E7FF);

  // ── Surfaces ───────────────────────────────────────────────────────────────
  /// App background — very light neutral gray.
  static const Color background = Color(0xFFF5F6FA);

  /// Card and AppBar surface — pure white.
  static const Color surface = Color(0xFFFFFFFF);
  static const Color cardBg = Color(0xFFFFFFFF);

  /// Input and chip fill — slightly off-white.
  static const Color surfaceVariant = Color(0xFFF1F2F8);

  // ── Text ───────────────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF111827);    // near-black
  static const Color textSecondary = Color(0xFF6B7280);  // medium gray
  static const Color textHint = Color(0xFF9CA3AF);       // light gray
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // ── Status — semantic only, never decorative ───────────────────────────────
  /// Green: completed / success only.
  static const Color success = Color(0xFF16A34A);
  static const Color successLight = Color(0xFFDCFCE7);

  /// Amber: pending / in-progress / warning only.
  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFEF3C7);

  /// Red: error / critical / cancelled only.
  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEE2E2);

  /// Blue: informational only.
  static const Color info = Color(0xFF2563EB);
  static const Color infoLight = Color(0xFFDBEAFE);

  // ── Borders & Dividers ─────────────────────────────────────────────────────
  static const Color border = Color(0xFFE5E7EB);
  static const Color divider = Color(0xFFF3F4F6);

  // ── Neutral Indicators ─────────────────────────────────────────────────────
  /// Used for inactive stages and neutral icons
  static const Color neutralIndicator = Color(0xFF9CA3AF);
  static const Color neutralBg = Color(0xFFF1F2F8);

  // ── Cool-Toned Stage Colors ────────────────────────────────────────────────
  /// Replaces the old 'rainbow' with a cohesive, professional industrial palette.
  static const Color stageRaw = Color(0xFF3730A3);       // Deep Indigo
  static const Color stagePolish = Color(0xFF4F46E5);    // Primary Indigo
  static const Color stageGold = Color(0xFF0284C7);      // Ocean Blue
  static const Color stageMena = Color(0xFF0D9488);      // Teal
  static const Color stagePackaging = Color(0xFF475569); // Slate
  static const Color stageMetal = Color(0xFF6B7280);     // Neutral Gray

  // ── On-surface tokens ──────────────────────────────────────────────────────
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onSurface = Color(0xFF111827);
  static const Color onSurfaceVariant = Color(0xFF6B7280);

  // ── Secondary accent (amber / gold — bangle theme) ────────────────────────
  static const Color secondary = Color(0xFFD97706);
  static const Color secondaryLight = Color(0xFFFCD34D);
  static const Color secondaryContainer = Color(0xFFFEF3C7);
}
