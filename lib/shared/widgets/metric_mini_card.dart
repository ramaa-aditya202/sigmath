import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import 'glass_surface_card.dart';

/// Dark glass mini-card with top centered 42Ã—2px neon accent bar (from Trackizer Home).
class MetricMiniCard extends StatelessWidget {
  const MetricMiniCard({
    super.key,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return GlassSurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      borderRadius: 16,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 2,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withValues(alpha: 0.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TrackizerTypography.bodySmall.copyWith(
              color: TrackizerColors.grey40,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TrackizerTypography.h3.copyWith(
              fontWeight: FontWeight.w700,
              color: TrackizerColors.white,
            ),
          ),
        ],
      ),
    );
  }
}
