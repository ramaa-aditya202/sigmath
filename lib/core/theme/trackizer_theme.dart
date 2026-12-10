import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'trackizer_colors.dart';
import 'trackizer_typography.dart';

abstract final class TrackizerTheme {
  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: TrackizerTypography.fontFamily,
      scaffoldBackgroundColor: TrackizerColors.gray100,
      canvasColor: TrackizerColors.gray100,
      colorScheme: const ColorScheme.dark(
        primary: TrackizerColors.accentCoral,
        secondary: TrackizerColors.accentCyan,
        tertiary: TrackizerColors.primaryPurpleUi,
        surface: TrackizerColors.grey80,
        onPrimary: TrackizerColors.white,
        onSecondary: TrackizerColors.gray100,
        onSurface: TrackizerColors.white,
        outline: TrackizerColors.grey70,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: TrackizerColors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          fontFamily: TrackizerTypography.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: TrackizerColors.grey30,
        ),
      ),
      textTheme: const TextTheme(
        displayMedium: TrackizerTypography.h7,
        headlineLarge: TrackizerTypography.h6,
        headlineMedium: TrackizerTypography.h5,
        headlineSmall: TrackizerTypography.h4,
        titleLarge: TrackizerTypography.h3,
        titleMedium: TrackizerTypography.h2,
        titleSmall: TrackizerTypography.h1,
        bodyLarge: TrackizerTypography.bodyLarge,
        bodyMedium: TrackizerTypography.bodyMedium,
        bodySmall: TrackizerTypography.bodySmall,
      ),
      dividerColor: TrackizerColors.grey70,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: TrackizerColors.surfaceElevated,
        contentTextStyle: TrackizerTypography.bodyMedium.copyWith(
          color: TrackizerColors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
