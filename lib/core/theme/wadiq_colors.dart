import 'package:flutter/material.dart';

class WadiqColors {
  WadiqColors._();

  // Background & Surfaces (Deep Emerald Green Theme)
  static const Color obsidianBlack = Color(0xFF0C1D1D);
  static const Color darkCharcoal = Color(0xFF0F2624);
  static const Color cardSurface = Color(0xFF0D2321);
  static const Color elevatedSurface = Color(0xFF14312E);
  static const Color surfaceBorder = Color(0xFF1E443E);

  // Semantic Green Palette
  static const Color deepGreenBg = Color(0xFF0C1D1D);
  static const Color cardGreenDark = Color(0xFF0D2321);
  static const Color primaryGreen = Color(0xFF109F6B);
  static const Color emeraldBright = Color(0xFF1EE37E);
  static const Color tealGreen = Color(0xFF1D6959);

  // Primary Accent (Green — replaces legacy Amber/Orange across the app)
  static const Color primaryAmber = Color(0xFF109F6B);
  static const Color amberLight = Color(0xFF1EE37E);
  static const Color amberDark = Color(0xFF1D6959);
  static const Color amberGlow = Color(0x66109F6B);

  // Gradients
  static const LinearGradient amberGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1EE37E),
      Color(0xFF109F6B),
    ],
  );

  static const LinearGradient greenGradient = amberGradient;

  static const LinearGradient cardGlowGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [
      Color(0x1A109F6B),
      Color(0x000C1D1D),
    ],
  );

  static const LinearGradient videoOverlayGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      Color(0x99000000),
      Color(0xDE000000),
    ],
  );

  // Typography
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFA8C4BC);
  static const Color textMuted = Color(0xFF6E8D85);

  // Interactive & Status
  static const Color success = Color(0xFF109F6B);
  static const Color alert = Color(0xFFEF4444);
  static const Color info = Color(0xFF1D6959);
  static const Color divider = Color(0xFF183632);
}
