import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';

/// Dark pill segmented control matching Trackizer Home ("Your subscriptions" / "Upcoming bills").
class SegmentedPillToggle extends StatelessWidget {
  const SegmentedPillToggle({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: TrackizerColors.gray100,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TrackizerColors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final selected = index == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? TrackizerColors.surfaceCard
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: selected
                      ? Border.all(
                          color: TrackizerColors.white.withValues(alpha: 0.1),
                        )
                      : null,
                ),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TrackizerTypography.h1.copyWith(
                    color: selected
                        ? TrackizerColors.white
                        : TrackizerColors.grey40,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
