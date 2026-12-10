import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';

/// 3px rounded progress bar with glowing neon fill (from Trackizer Spending & Budgets).
class NeonProgressBar extends StatelessWidget {
  const NeonProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.height = 3.5,
  });

  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fillWidth = constraints.maxWidth * clamped;
        return Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: TrackizerColors.grey70,
            borderRadius: BorderRadius.circular(height),
          ),
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            width: fillWidth,
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(height),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.55),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
