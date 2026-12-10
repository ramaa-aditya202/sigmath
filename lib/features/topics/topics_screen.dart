import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/storyboard/storyboard_models.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/multi_segment_arc_gauge.dart';
import '../../shared/widgets/neon_progress_bar.dart';

/// Trackizer "Spending & Budgets" screen adapted for SMPâ€“SMA Math Topics.
class TopicsScreen extends StatelessWidget {
  const TopicsScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.onOpenSettings,
    required this.onOpenSolution,
    required this.onRequestNewJson,
  });

  final SolutionRepository repository;
  final AppSettingsController settings;
  final VoidCallback onOpenSettings;
  final ValueChanged<SolutionRecord> onOpenSolution;
  final VoidCallback onRequestNewJson;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(settings.locale);
    final counts = repository.countsByTopic;
    final total = repository.allSolutions.length;

    final segments = [
      ArcSegment(
        value: (counts[MathTopic.algebra] ?? 0) + 1,
        color: TrackizerColors.accentCyan,
      ),
      ArcSegment(
        value: (counts[MathTopic.trigonometry] ?? 0) + 1,
        color: TrackizerColors.accentCoral,
      ),
      ArcSegment(
        value: (counts[MathTopic.geometry2d] ?? 0) +
            (counts[MathTopic.inequalities] ?? 0) +
            1,
        color: TrackizerColors.primaryPurpleUi,
      ),
    ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
        children: [
          Row(
            children: [
              const SizedBox(width: 40),
              Expanded(
                child: Text(
                  s.topicsTitle,
                  textAlign: TextAlign.center,
                  style: TrackizerTypography.bodyLarge.copyWith(
                    color: TrackizerColors.grey30,
                  ),
                ),
              ),
              IconButton(
                onPressed: onOpenSettings,
                icon: const Icon(
                  Icons.settings_outlined,
                  color: TrackizerColors.grey30,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: MultiSegmentArcGauge(
              segments: segments,
              centerContent: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total',
                    style: TrackizerTypography.h6,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '6 ${s.activeTopicsLabel.toLowerCase()}',
                    style: TrackizerTypography.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          GlassSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: TrackizerColors.accentCyan,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    s.topicsOnTrack,
                    style: TrackizerTypography.h2,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...MathTopic.values.map((topic) {
            final items = repository.byTopic(topic);
            final count = items.length;
            final progress = (count / 3.0).clamp(0.18, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassSurfaceCard(
                onTap: () {
                  if (items.isNotEmpty) {
                    onOpenSolution(items.first);
                  } else {
                    onRequestNewJson();
                  }
                },
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: topic.accentColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            topic.iconData,
                            color: topic.accentColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.topicName(topic),
                                style: TrackizerTypography.h2,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                count > 0
                                    ? items.first.title
                                    : s.openTopicAction,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TrackizerTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '$count ${s.solvedWord}',
                              style: TrackizerTypography.h2,
                            ),
                            Text(
                              count > 0 ? s.practiceDemosLabel : 'JSON / AI',
                              style: TrackizerTypography.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    NeonProgressBar(
                      progress: progress,
                      color: topic.accentColor,
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
