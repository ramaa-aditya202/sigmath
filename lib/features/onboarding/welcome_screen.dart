import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../shared/widgets/primary_glow_button.dart';

/// Trackizer "Welcome Screen" adaptation with floating dark squircle math symbol tiles.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.settings,
    required this.onContinue,
    required this.onOpenSettings,
  });

  final AppSettingsController settings;
  final VoidCallback onContinue;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(settings.locale);

    return Scaffold(
      backgroundColor: TrackizerColors.gray100,
      body: Stack(
        children: [
          // Ambient glowing radial backdrops matching Trackizer Welcome Screen
          Positioned(
            top: -80,
            left: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TrackizerColors.primaryPurple.withValues(alpha: 0.22),
                boxShadow: [
                  BoxShadow(
                    color: TrackizerColors.primaryPurple.withValues(alpha: 0.26),
                    blurRadius: 90,
                    spreadRadius: 30,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 110,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: TrackizerColors.accentCoral.withValues(alpha: 0.14),
                boxShadow: [
                  BoxShadow(
                    color: TrackizerColors.accentCoral.withValues(alpha: 0.2),
                    blurRadius: 90,
                    spreadRadius: 20,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  // Brand mark header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              TrackizerColors.accentCoral,
                              TrackizerColors.primaryPurple,
                            ],
                          ),
                          border: Border.all(
                            color: TrackizerColors.white.withValues(alpha: 0.4),
                            width: 1.5,
                          ),
                        ),
                        child: const Center(
                          child: Text(
                            'Î£',
                            style: TextStyle(
                              fontFamily: TrackizerTypography.fontFamily,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: TrackizerColors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        s.appName,
                        style: TrackizerTypography.h4.copyWith(
                          letterSpacing: 2.2,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Floating dark squircle tiles inspired by Trackizer Welcome screen
                  SizedBox(
                    height: 300,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          top: 8,
                          left: 72,
                          child: _MathSquircleTile(
                            symbol: 'âˆ«',
                            size: 68,
                            angle: -0.22,
                            color: TrackizerColors.accentCoral,
                          ),
                        ),
                        Positioned(
                          top: 52,
                          right: 22,
                          child: _MathSquircleTile(
                            symbol: 'Ï€',
                            size: 84,
                            angle: 0.16,
                            color: TrackizerColors.accentCyan,
                          ),
                        ),
                        Positioned(
                          top: 120,
                          left: 14,
                          child: _MathSquircleTile(
                            symbol: 'âˆšx',
                            size: 76,
                            angle: -0.14,
                            color: TrackizerColors.primaryPurpleUi,
                          ),
                        ),
                        Positioned(
                          bottom: 12,
                          child: _MathSquircleTile(
                            symbol: 'xÂ²',
                            size: 112,
                            angle: 0.04,
                            color: TrackizerColors.accentCoral50,
                            glow: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    s.welcomeTagline,
                    textAlign: TextAlign.center,
                    style: TrackizerTypography.bodyLarge.copyWith(
                      color: TrackizerColors.grey20,
                    ),
                  ),
                  const SizedBox(height: 28),
                  PrimaryGlowButton(
                    label: s.getStarted,
                    onPressed: onContinue,
                  ),
                  const SizedBox(height: 14),
                  SecondaryDarkButton(
                    label: s.openSettings,
                    onPressed: onOpenSettings,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MathSquircleTile extends StatelessWidget {
  const _MathSquircleTile({
    required this.symbol,
    required this.size,
    required this.angle,
    required this.color,
    this.glow = false,
  });

  final String symbol;
  final double size;
  final double angle;
  final Color color;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: TrackizerColors.surfaceCard,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(
            color: TrackizerColors.white.withValues(alpha: 0.1),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: glow
                  ? color.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.45),
              blurRadius: glow ? 32 : 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Center(
          child: Text(
            symbol,
            style: TextStyle(
              fontFamily: TrackizerTypography.fontFamily,
              fontSize: size * 0.38,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
