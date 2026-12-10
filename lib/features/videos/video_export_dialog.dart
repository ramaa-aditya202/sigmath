import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/storyboard/storyboard_models.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glowing_arc_gauge.dart';
import '../../shared/widgets/primary_glow_button.dart';
import '../player/services/tts_audio_sync_service.dart';
import 'services/video_export_service.dart';

/// Trackizer modal dialog driving deterministic MediaCodec MP4 export with live progress.
class VideoExportDialog extends StatefulWidget {
  const VideoExportDialog({
    super.key,
    required this.solution,
    required this.storyboard,
    required this.clips,
    required this.stageUrl,
    required this.settings,
    required this.repository,
    this.exportService,
  });

  final SolutionRecord solution;
  final SigmathStoryboard storyboard;
  final List<SceneAudioClip> clips;
  final String stageUrl;
  final AppSettingsController settings;
  final SolutionRepository repository;
  final VideoExportService? exportService;

  @override
  State<VideoExportDialog> createState() => _VideoExportDialogState();
}

class _VideoExportDialogState extends State<VideoExportDialog> {
  late final VideoExportService _service;
  StreamSubscription<VideoExportProgress>? _progressSub;

  VideoExportProgress _progress = const VideoExportProgress(
    stage: 'rendering',
    progress: 0.02,
  );
  ExportedVideoRecord? _completedRecord;
  String? _errorMessage;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _service = widget.exportService ?? VideoExportService();
    _progressSub = _service.progressStream.listen((p) {
      if (mounted) setState(() => _progress = p);
    });
    _startExport();
  }

  @override
  void dispose() {
    _progressSub?.cancel();
    super.dispose();
  }

  Future<void> _startExport() async {
    setState(() {
      _errorMessage = null;
      _completedRecord = null;
      _progress = const VideoExportProgress(stage: 'rendering', progress: 0.02);
    });

    try {
      final record = await _service.exportSolution(
        solution: widget.solution,
        storyboard: widget.storyboard,
        clips: widget.clips,
        stageUrl: widget.stageUrl,
        preset: widget.settings.exportPreset,
        aspect: widget.settings.aspectPreset,
        repository: widget.repository,
      );
      if (!mounted) return;
      setState(() => _completedRecord = record);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    }
  }

  String _stageLabel(AppStrings s) {
    return switch (_progress.stage) {
      'audio' => s.stageEncodingAudio,
      'muxing' => s.stageMuxingMp4,
      _ => s.stageRenderingFrames,
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);
    final done = _completedRecord != null;
    final hasError = _errorMessage != null;

    return Dialog(
      backgroundColor: TrackizerColors.grey80,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              done
                  ? s.exportDoneTitle
                  : (hasError ? 'Export Error' : s.exportingTitle),
              style: TrackizerTypography.h4,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (!done && !hasError) ...[
              GlowingArcGauge(
                progress: _progress.progress,
                size: 190,
                accentColor: TrackizerColors.accentCoral,
                centerContent: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(_progress.progress * 100).round()}%',
                      style: TrackizerTypography.h5,
                    ),
                    if (_progress.totalFrames > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${_progress.currentFrame}/${_progress.totalFrames}',
                        style: TrackizerTypography.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _stageLabel(s),
                textAlign: TextAlign.center,
                style: TrackizerTypography.bodyMedium,
              ),
              const SizedBox(height: 18),
              SecondaryDarkButton(
                label: s.cancelLabel,
                height: 44,
                onPressed: _cancelling
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        setState(() => _cancelling = true);
                        await _service.cancelExport();
                        if (mounted) nav.pop();
                      },
              ),
            ] else if (done) ...[
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: TrackizerColors.accentCyan.withValues(alpha: 0.16),
                  border: Border.all(color: TrackizerColors.accentCyan),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: TrackizerColors.accentCyan,
                  size: 34,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.exportDoneSubtitle,
                textAlign: TextAlign.center,
                style: TrackizerTypography.bodyMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '${_completedRecord!.resolution} • ${(_completedRecord!.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                style: TrackizerTypography.bodySmall.copyWith(
                  color: TrackizerColors.accentCyan,
                ),
              ),
              const SizedBox(height: 18),
              PrimaryGlowButton(
                label: s.playVideoLabel,
                icon: Icons.play_arrow_rounded,
                height: 46,
                onPressed: () => _service.openVideo(_completedRecord!.filePath),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SecondaryDarkButton(
                      label: s.shareVideoLabel,
                      icon: Icons.share_rounded,
                      height: 44,
                      onPressed: () => _service.shareVideo(
                        _completedRecord!.filePath,
                        _completedRecord!.title,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SecondaryDarkButton(
                      label: s.doneLabel,
                      height: 44,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TrackizerTypography.bodyMedium.copyWith(
                  color: TrackizerColors.accentCoral,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SecondaryDarkButton(
                      label: s.t('Tutup', 'Close'),
                      height: 44,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryGlowButton(
                      label: s.retryLabel,
                      height: 44,
                      onPressed: _startExport,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
