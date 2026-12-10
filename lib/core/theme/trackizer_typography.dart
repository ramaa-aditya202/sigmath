import 'package:material_ui/material_ui.dart';

import 'trackizer_colors.dart';

/// Exact Trackizer Design System typography scale (Inter).
abstract final class TrackizerTypography {
  static const String fontFamily = 'Inter';

  static const TextStyle h1 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    color: TrackizerColors.white,
  );

  static const TextStyle h2 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    color: TrackizerColors.white,
  );

  static const TextStyle h3 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
    color: TrackizerColors.white,
  );

  static const TextStyle h4 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    height: 32 / 20,
    fontWeight: FontWeight.w700,
    color: TrackizerColors.white,
  );

  static const TextStyle h5 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    height: 36 / 24,
    fontWeight: FontWeight.w700,
    color: TrackizerColors.white,
  );

  static const TextStyle h6 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    height: 48 / 32,
    fontWeight: FontWeight.w700,
    color: TrackizerColors.white,
  );

  static const TextStyle h7 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 40,
    height: 1.0,
    fontWeight: FontWeight.w700,
    color: TrackizerColors.white,
  );

  static const TextStyle subtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    height: 32 / 20,
    fontWeight: FontWeight.w500,
    color: TrackizerColors.white,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    color: TrackizerColors.grey20,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    color: TrackizerColors.grey30,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
    color: TrackizerColors.grey40,
  );
}
