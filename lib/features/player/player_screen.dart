import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../data/solution_repository.dart';
import '../../shared/widgets/glass_surface_card.dart';
import '../../shared/widgets/notched_detail_sheet.dart';
import '../videos/video_export_dialog.dart';
import 'controllers/player_controller.dart';
import 'services/offline_web_server.dart';

/// Interactive Math Video Player powered by offline WebView (GSAP + KaTeX + SVG)
/// synchronized 1:1 with per-scene TTS WAV audio.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.solution,
    required this.repository,
    required this.settings,
  });

  final SolutionRecord solution;
  final SolutionRepository repository;
  final AppSettingsController settings;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final PlayerController _controller;
  WebViewController? _webViewController;
  bool _serverReady = false;
  bool _stepsExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = PlayerController(
      solution: widget.solution,
      speechRate: widget.settings.ttsRate,
    );
    _bootStage();
  }

  Future<void> _bootStage() async {
    try {
      await OfflineWebServer.instance.ensureStarted();
      if (!kIsWeb) {
        final wv = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(TrackizerColors.gray100)
          ..addJavaScriptChannel(
            'SigmathBridge',
            onMessageReceived: (msg) =>
                _controller.handleBridgeMessage(msg.message),
          )
          ..loadRequest(Uri.parse(OfflineWebServer.instance.stageUrl));
        _webViewController = wv;
        _controller.attachWebView(wv);
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _serverReady = true);
    unawaited(_controller.initializeAudio());
  }

  @override
  void dispose() {
    if (_controller.isFullscreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _controller.dispose();
    super.dispose();
  }

  void _toggleFullscreen() {
    _controller.toggleFullscreen();
    if (_controller.isFullscreen) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _showExportPreview(AppStrings s) {
    final res = switch (widget.settings.exportPreset) {
      VideoExportPreset.hd720p24 => '1280Ã—720 @ 24fps',
      VideoExportPreset.hd720p30 => '1280Ã—720 @ 30fps',
      VideoExportPreset.fhd1080p30 => '1920Ã—1080 @ 30fps',
    };
    final ratio =
        widget.settings.aspectPreset == VideoAspectPreset.landscape16x9
        ? '16:9 (Landscape)'
        : '9:16 (Vertical)';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NotchedDetailSheet(
        headerTitle: s.exportMp4,
        heroIcon: Icons.movie_filter_rounded,
        heroColor: TrackizerColors.accentCoral,
        title: widget.solution.title,
        subtitle: s.t(
          'Render offline ke MP4 dengan Android MediaCodec',
          'Offline MP4 render via Android MediaCodec',
        ),
        rows: [
          DetailFieldRow(label: s.t('Resolusi', 'Resolution'), value: res),
          DetailFieldRow(label: s.t('Rasio', 'Aspect Ratio'), value: ratio),
          DetailFieldRow(
            label: s.t('Durasi', 'Duration'),
            value: '${_controller.totalDuration.toStringAsFixed(1)}s',
          ),
          DetailFieldRow(
            label: 'Audio',
            value: _controller.audioAvailable
                ? 'TTS AAC 44.1kHz'
                : s.t('Tanpa Audio', 'Silent'),
          ),
        ],
        actionLabel: s.startExportMp4,
        usePrimaryGlow: true,
        onAction: () async {
          Navigator.of(ctx).pop();
          await _controller.pause();
          await OfflineWebServer.instance.ensureStarted();
          if (!mounted) return;
          await showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => VideoExportDialog(
              solution: widget.solution,
              storyboard: _controller.storyboard,
              clips: _controller.clips,
              stageUrl: OfflineWebServer.instance.stageUrl,
              settings: widget.settings,
              repository: widget.repository,
            ),
          );
        },
      ),
    );
  }

  String _fmtSec(double sec) {
    final s = sec.round().clamp(0, 3600);
    final m = s ~/ 60;
    final rem = s % 60;
    return '${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);

    return AnimatedBuilder(
      animation: Listenable.merge([_controller, widget.repository]),
      builder: (context, _) {
        final currentRecord = widget.repository.allSolutions.firstWhere(
          (item) => item.id == widget.solution.id,
          orElse: () => widget.solution,
        );
        final isBookmarked = currentRecord.isBookmarked;
        final scene = _controller.currentScene;
        final totalScenes = _controller.storyboard.scenes.length;

        return Scaffold(
          backgroundColor: TrackizerColors.gray100,
          body: SafeArea(
            child: Column(
              children: [
                if (!_controller.isFullscreen)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.solution.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TrackizerTypography.h2,
                              ),
                              Text(
                                '${s.topicName(widget.solution.topic)} â€¢ ${_controller.audioAvailable ? s.audioSynced : s.visualOnlyMode}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TrackizerTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => widget.repository.toggleBookmark(
                            widget.solution.id,
                          ),
                          icon: Icon(
                            isBookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: isBookmarked
                                ? TrackizerColors.accentCoral
                                : TrackizerColors.grey30,
                          ),
                        ),
                        IconButton(
                          onPressed: () => _showExportPreview(s),
                          tooltip: s.exportMp4,
                          icon: const Icon(
                            Icons.download_rounded,
                            color: TrackizerColors.accentCyan,
                          ),
                        ),
                      ],
                    ),
                  ),

                // WebView animation stage
                Expanded(
                  flex: _controller.isFullscreen ? 1 : 6,
                  child: Container(
                    margin: _controller.isFullscreen
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: TrackizerColors.gray100,
                      borderRadius: BorderRadius.circular(
                        _controller.isFullscreen ? 0 : 18,
                      ),
                      border: _controller.isFullscreen
                          ? null
                          : Border.all(
                              color: TrackizerColors.white.withValues(
                                alpha: 0.08,
                              ),
                            ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        if (_serverReady && !kIsWeb && _webViewController != null)
                          WebViewWidget(controller: _webViewController!)
                        else
                          Center(
                            child: Text(
                              scene.displayCaption,
                              style: TrackizerTypography.bodyLarge,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        if (_controller.isPreparing)
                          Container(
                            color: TrackizerColors.gray100.withValues(
                              alpha: 0.88,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const CircularProgressIndicator(
                                    color: TrackizerColors.accentCoral,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    s.preparingStage,
                                    style: TrackizerTypography.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: IconButton(
                            style: IconButton.styleFrom(
                              backgroundColor: TrackizerColors.grey80
                                  .withValues(alpha: 0.78),
                            ),
                            onPressed: _toggleFullscreen,
                            icon: Icon(
                              _controller.isFullscreen
                                  ? Icons.fullscreen_exit_rounded
                                  : Icons.fullscreen_rounded,
                              color: TrackizerColors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Controls & caption area
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    children: [
                      // Active subtitle caption
                      GlassSurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        borderRadius: 12,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: TrackizerColors.accentCoral.withValues(
                                  alpha: 0.16,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_controller.currentSceneIndex + 1}/$totalScenes',
                                style: TrackizerTypography.bodySmall.copyWith(
                                  color: TrackizerColors.accentCoral50,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                scene.displayCaption,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TrackizerTypography.bodyMedium.copyWith(
                                  color: TrackizerColors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Seekbar with scene markers
                      _SceneSeekbar(
                        progress: _controller.progress,
                        totalDuration: _controller.totalDuration,
                        sceneStarts: _controller.sceneStarts,
                        onChangeStart: (_) => _controller.beginScrub(),
                        onChanged: _controller.updateScrub,
                        onChangeEnd: _controller.endScrub,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _fmtSec(_controller.currentTime),
                              style: TrackizerTypography.bodySmall,
                            ),
                            Text(
                              _fmtSec(_controller.totalDuration),
                              style: TrackizerTypography.bodySmall,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 4),

                      // Playback transport row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _controller.cycleSpeed,
                            child: Text(
                              '${_controller.playbackSpeed}x',
                              style: TrackizerTypography.h2.copyWith(
                                color: TrackizerColors.accentCyan,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                onPressed: _controller.currentSceneIndex > 0
                                    ? () => _controller.jumpToScene(
                                        _controller.currentSceneIndex - 1,
                                      )
                                    : null,
                                icon: const Icon(
                                  Icons.skip_previous_rounded,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: _controller.togglePlayPause,
                                child: Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: TrackizerColors.coralCtaGradient,
                                    boxShadow: [
                                      BoxShadow(
                                        color: TrackizerColors.accentCoral
                                            .withValues(alpha: 0.45),
                                        blurRadius: 18,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _controller.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: TrackizerColors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                onPressed:
                                    _controller.currentSceneIndex <
                                        totalScenes - 1
                                    ? () => _controller.jumpToScene(
                                        _controller.currentSceneIndex + 1,
                                      )
                                    : null,
                                icon: const Icon(
                                  Icons.skip_next_rounded,
                                  size: 28,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: _controller.toggleMute,
                            icon: Icon(
                              _controller.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              color: _controller.isMuted
                                  ? TrackizerColors.grey40
                                  : TrackizerColors.white,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Expandable readable steps list
                if (!_controller.isFullscreen)
                  Container(
                    decoration: BoxDecoration(
                      color: TrackizerColors.grey80,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                      border: Border(
                        top: BorderSide(
                          color: TrackizerColors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () => setState(
                            () => _stepsExpanded = !_stepsExpanded,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.format_list_numbered_rounded,
                                  color: TrackizerColors.primaryPurpleUi,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  s.playerStepsTab,
                                  style: TrackizerTypography.h2,
                                ),
                                const Spacer(),
                                Icon(
                                  _stepsExpanded
                                      ? Icons.keyboard_arrow_down_rounded
                                      : Icons.keyboard_arrow_up_rounded,
                                  color: TrackizerColors.grey30,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_stepsExpanded)
                          SizedBox(
                            height: 150,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              itemCount: totalScenes,
                              itemBuilder: (context, idx) {
                                final sc = _controller.storyboard.scenes[idx];
                                final active =
                                    idx == _controller.currentSceneIndex;
                                return ListTile(
                                  dense: true,
                                  onTap: () => _controller.jumpToScene(idx),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  tileColor: active
                                      ? TrackizerColors.accentCoral.withValues(
                                          alpha: 0.14,
                                        )
                                      : Colors.transparent,
                                  leading: CircleAvatar(
                                    radius: 12,
                                    backgroundColor: active
                                        ? TrackizerColors.accentCoral
                                        : TrackizerColors.grey70,
                                    child: Text(
                                      '${idx + 1}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: TrackizerColors.white,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    sc.title,
                                    style: TrackizerTypography.h1,
                                  ),
                                  subtitle: Text(
                                    sc.displayCaption,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TrackizerTypography.bodySmall,
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SceneSeekbar extends StatelessWidget {
  const _SceneSeekbar({
    required this.progress,
    required this.totalDuration,
    required this.sceneStarts,
    required this.onChangeStart,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final double progress;
  final double totalDuration;
  final List<double> sceneStarts;
  final ValueChanged<double> onChangeStart;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Scene chapter markers behind slider thumb
        if (totalDuration > 0 && sceneStarts.length > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SizedBox(
                  height: 12,
                  width: constraints.maxWidth,
                  child: Stack(
                    children: sceneStarts.skip(1).map((startSec) {
                      final frac = (startSec / totalDuration).clamp(0.0, 1.0);
                      return Positioned(
                        left: constraints.maxWidth * frac - 1,
                        top: 3,
                        child: Container(
                          width: 2,
                          height: 6,
                          color: TrackizerColors.white.withValues(alpha: 0.45),
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: TrackizerColors.accentCoral,
            inactiveTrackColor: TrackizerColors.grey70,
            thumbColor: TrackizerColors.white,
            overlayColor: TrackizerColors.accentCoral.withValues(alpha: 0.2),
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: progress.clamp(0.0, 1.0),
            onChangeStart: onChangeStart,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}
