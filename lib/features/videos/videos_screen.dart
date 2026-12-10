import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/notched_detail_sheet.dart';
import '../../shared/widgets/primary_glow_button.dart';
import 'services/video_export_service.dart';

/// Gallery of exported MP4 math explanation videos with Play, Share, and Delete.
class VideosScreen extends StatelessWidget {
  VideosScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.onOpenSettings,
    VideoExportService? exportService,
  }) : _exportService = exportService ?? VideoExportService();

  final SolutionRepository repository;
  final AppSettingsController settings;
  final VoidCallback onOpenSettings;
  final VideoExportService _exportService;

  void _showMetadataSheet(
    BuildContext context,
    AppStrings s, {
    ExportedVideoRecord? video,
  }) {
    final resolutionLabel = switch (settings.exportPreset) {
      VideoExportPreset.hd720p24 => '1280×720 • 24 fps',
      VideoExportPreset.hd720p30 => '1280×720 • 30 fps',
      VideoExportPreset.fhd1080p30 => '1920×1080 • 30 fps',
    };
    final aspectLabel = settings.aspectPreset == VideoAspectPreset.landscape16x9
        ? '16:9 (Landscape)'
        : '9:16 (Vertical)';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NotchedDetailSheet(
        headerTitle: s.t('Info Video MP4', 'MP4 Video Info'),
        heroIcon: Icons.movie_creation_rounded,
        heroColor: TrackizerColors.accentCyan,
        title:
            video?.title ??
            s.t('Persamaan & Grafik Kuadrat', 'Quadratic Equation & Graph'),
        subtitle: video != null
            ? '${video.durationSec.toStringAsFixed(1)}s'
            : s.t('Pratinjau Preset Ekspor', 'Export Preset Preview'),
        rows: [
          DetailFieldRow(
            label: s.t('Resolusi', 'Resolution'),
            value: video?.resolution ?? resolutionLabel,
          ),
          DetailFieldRow(
            label: s.t('Rasio', 'Aspect Ratio'),
            value: aspectLabel,
          ),
          const DetailFieldRow(
            label: 'Codec',
            value: 'H.264 + AAC (MediaCodec)',
          ),
          DetailFieldRow(
            label: s.t('Ukuran', 'File Size'),
            value: video != null
                ? '${(video.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
                : '~4.2 MB (est.)',
          ),
          DetailFieldRow(
            label: s.t('Tanggal', 'Date'),
            value: DateFormat('dd.MM.yyyy').format(
              video?.createdAt ?? DateTime.now(),
            ),
          ),
        ],
        actionLabel: video != null ? s.playVideoLabel : s.t('Tutup', 'Close'),
        usePrimaryGlow: video != null,
        onAction: () async {
          Navigator.of(ctx).pop();
          if (video != null) {
            await _exportService.openVideo(video.filePath);
          }
        },
        extraActions: video == null
            ? null
            : [
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryDarkButton(
                        label: s.shareVideoLabel,
                        icon: Icons.share_rounded,
                        height: 46,
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await _exportService.shareVideo(
                            video.filePath,
                            video.title,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SecondaryDarkButton(
                        label: s.deleteVideoLabel,
                        icon: Icons.delete_outline_rounded,
                        height: 46,
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await repository.deleteExportedVideo(video.id);
                        },
                      ),
                    ),
                  ],
                ),
              ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(settings.locale);
    final videos = repository.exportedVideos;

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
                  s.videosTitle,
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
          const SizedBox(height: 18),
          if (videos.isEmpty)
            GlassSurfaceCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: TrackizerColors.accentCyan.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: TrackizerColors.accentCyan.withValues(alpha: 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.video_library_rounded,
                      color: TrackizerColors.accentCyan,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.noVideosTitle,
                    textAlign: TextAlign.center,
                    style: TrackizerTypography.h4,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.noVideosBody,
                    textAlign: TextAlign.center,
                    style: TrackizerTypography.bodyMedium,
                  ),
                  const SizedBox(height: 22),
                  SecondaryDarkButton(
                    label: s.previewMetadataSheet,
                    icon: Icons.receipt_long_rounded,
                    onPressed: () => _showMetadataSheet(context, s),
                  ),
                ],
              ),
            )
          else
            ...videos.map(
              (v) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassSurfaceCard(
                  onTap: () => _showMetadataSheet(context, s, video: v),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: TrackizerColors.accentCyan.withValues(
                            alpha: 0.16,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: TrackizerColors.accentCyan,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              v.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TrackizerTypography.h2,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${v.resolution} • ${v.durationSec.toStringAsFixed(1)}s • ${(v.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TrackizerTypography.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            _exportService.shareVideo(v.filePath, v.title),
                        icon: const Icon(
                          Icons.share_rounded,
                          color: TrackizerColors.grey30,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
