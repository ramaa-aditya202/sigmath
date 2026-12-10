import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/glowing_arc_gauge.dart';
import '../../shared/widgets/metric_mini_card.dart';
import '../../shared/widgets/segmented_pill_toggle.dart';

/// Trackizer "Home" screen adapted for Sigmath progress & math history.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.onOpenTopics,
    required this.onOpenSettings,
    required this.onOpenSolution,
  });

  final SolutionRepository repository;
  final AppSettingsController settings;
  final VoidCallback onOpenTopics;
  final VoidCallback onOpenSettings;
  final ValueChanged<SolutionRecord> onOpenSolution;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedSegment = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);
    final all = widget.repository.allSolutions;
    final saved = widget.repository.bookmarkedSolutions;
    final displayed = _selectedSegment == 0 ? all : saved;
    final solvedWeek = widget.repository.solvedThisWeekCount;
    final goal = widget.settings.weeklyGoal;
    final activeTopics = widget.repository.countsByTopic.values
        .where((c) => c > 0)
        .length;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            decoration: BoxDecoration(
              color: TrackizerColors.grey80,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
              border: Border(
                bottom: BorderSide(
                  color: TrackizerColors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 40),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    TrackizerColors.accentCoral,
                                    TrackizerColors.primaryPurple,
                                  ],
                                ),
                              ),
                              child: const Center(
                                child: Text(
                                  'Î£',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: TrackizerColors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.appName,
                              style: TrackizerTypography.h2.copyWith(
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: widget.onOpenSettings,
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: TrackizerColors.grey30,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  GlowingArcGauge(
                    progress: goal > 0 ? solvedWeek / goal : 0.0,
                    size: 246,
                    centerContent: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$solvedWeek / $goal',
                          style: TrackizerTypography.h7.copyWith(fontSize: 38),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.weeklyProgress,
                          style: TrackizerTypography.bodySmall.copyWith(
                            color: TrackizerColors.grey30,
                          ),
                        ),
                        const SizedBox(height: 14),
                        GestureDetector(
                          onTap: widget.onOpenTopics,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: TrackizerColors.grey70.withValues(
                                alpha: 0.75,
                              ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: TrackizerColors.white.withValues(
                                  alpha: 0.12,
                                ),
                              ),
                            ),
                            child: Text(
                              s.seeTopics,
                              style: TrackizerTypography.h1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: MetricMiniCard(
                          label: s.solvedCountLabel,
                          value: '${all.length}',
                          accentColor: TrackizerColors.accentCoral,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricMiniCard(
                          label: s.savedVideosLabel,
                          value: '${widget.repository.exportedVideos.length}',
                          accentColor: TrackizerColors.primaryPurpleUi,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricMiniCard(
                          label: s.activeTopicsLabel,
                          value: '$activeTopics',
                          accentColor: TrackizerColors.accentCyan,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          sliver: SliverToBoxAdapter(
            child: SegmentedPillToggle(
              labels: [s.recentHistory, s.bookmarked],
              selectedIndex: _selectedSegment,
              onChanged: (idx) => setState(() => _selectedSegment = idx),
            ),
          ),
        ),
        if (displayed.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            sliver: SliverToBoxAdapter(
              child: GlassSurfaceCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      _selectedSegment == 1
                          ? Icons.bookmark_border_rounded
                          : Icons.auto_awesome_rounded,
                      size: 36,
                      color: TrackizerColors.grey40,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _selectedSegment == 1
                          ? s.noSavedSolutions
                          : s.noRecentSolutions,
                      textAlign: TextAlign.center,
                      style: TrackizerTypography.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 116),
            sliver: SliverList.separated(
              itemCount: displayed.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = displayed[index];
                final sceneCount = item.storyboard.scenes.length;
                return GlassSurfaceCard(
                  onTap: () => widget.onOpenSolution(item),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: item.topic.accentColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: item.topic.accentColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Icon(
                          item.topic.iconData,
                          color: item.topic.accentColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TrackizerTypography.h2,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${s.topicName(item.topic)} â€¢ $sceneCount ${s.sceneWord.toLowerCase()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TrackizerTypography.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (item.isBookmarked)
                        const Padding(
                          padding: EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.bookmark_rounded,
                            color: TrackizerColors.accentCoral,
                            size: 18,
                          ),
                        ),
                      const Icon(
                        Icons.play_circle_fill_rounded,
                        color: TrackizerColors.white,
                        size: 26,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
