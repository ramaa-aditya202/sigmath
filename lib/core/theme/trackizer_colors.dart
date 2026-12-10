import 'package:material_ui/material_ui.dart';

/// Exact Trackizer Design System color tokens extracted from Figma.
abstract final class TrackizerColors {
  // Greyscale surfaces & text
  static const Color gray100 = Color(0xFF0E0E12);
  static const Color grey80 = Color(0xFF1C1C23);
  static const Color grey70 = Color(0xFF353542);
  static const Color grey60 = Color(0xFF4E4E61);
  static const Color grey50 = Color(0xFF666680);
  static const Color grey40 = Color(0xFF83839C);
  static const Color grey30 = Color(0xFFA2A2B5);
  static const Color grey20 = Color(0xFFC1C1CD);
  static const Color grey10 = Color(0xFFE0E0E6);
  static const Color white = Color(0xFFFFFFFF);

  // Surface overlays used on cards, pills, and floating bars
  static const Color surfaceCard = Color(0xFF23232C);
  static const Color surfaceElevated = Color(0xFF2B2B36);
  static const Color navPillBg = Color(0xFF2E2E3A);

  // Coral-Orange Accent P
  static const Color accentCoral = Color(0xFFFF7966);
  static const Color accentCoral50 = Color(0xFFFFA699);
  static const Color accentCoral0 = Color(0xFFFFD2CC);

  // Neon Cyan Accent S
  static const Color accentCyan = Color(0xFF00FAD9);
  static const Color accentCyan50 = Color(0xFF7DFFEE);

  // Electric Purple Primary
  static const Color primaryPurple = Color(0xFF5E00F5);
  static const Color primaryPurple50 = Color(0xFF7722FF);
  static const Color primaryPurple20 = Color(0xFF924EFF);
  static const Color primaryPurpleUi = Color(0xFFAD7BFF);
  static const Color primaryPurple05 = Color(0xFFC9A7FF);
  static const Color primaryPurple0 = Color(0xFFE4D3FF);

  // Gradients
  static const LinearGradient coralCtaGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFA294), Color(0xFFFF7966)],
  );

  static const LinearGradient glassBorderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x26FFFFFF), Color(0x05FFFFFF)],
  );
}
