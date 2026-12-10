import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sigmath/core/settings/app_settings_controller.dart';
import 'package:sigmath/core/storyboard/sample_storyboards.dart';
import 'package:sigmath/data/solution_repository.dart';
import 'package:sigmath/features/player/services/tts_audio_sync_service.dart';
import 'package:sigmath/features/videos/services/video_export_service.dart';

class _FakeVideoExporterBridge implements VideoExporterBridge {
  final StreamController<VideoExportProgress> _ctrl =
      StreamController<VideoExportProgress>.broadcast();

  String? lastOutputPath;
  int? lastWidth;
  int? lastHeight;
  int? lastFps;
  String? sharedPath;
  String? openedPath;
  bool cancelled = false;

  @override
  Stream<VideoExportProgress> get progressStream => _ctrl.stream;

  @override
  Future<VideoExportResult> startExport({
    required String stageUrl,
    required String storyboardJson,
    required List<double> sceneDurationsSec,
    required List<String?> audioWavPaths,
    required int width,
    required int height,
    required int fps,
    required String outputPath,
    required String title,
  }) async {
    lastOutputPath = outputPath;
    lastWidth = width;
    lastHeight = height;
    lastFps = fps;

    _ctrl.add(
      const VideoExportProgress(
        stage: 'rendering',
        progress: 0.5,
        currentFrame: 120,
        totalFrames: 240,
      ),
    );
    _ctrl.add(const VideoExportProgress(stage: 'muxing', progress: 0.95));

    return VideoExportResult(
      filePath: outputPath,
      galleryUri: 'content://media/external/video/media/42',
      resolution: '${width}x$height • ${fps}fps',
      durationSec: sceneDurationsSec.fold<double>(0, (a, b) => a + b),
      fileSizeBytes: 3200000,
    );
  }

  @override
  Future<void> cancelExport() async {
    cancelled = true;
  }

  @override
  Future<void> openVideo({required String filePath}) async {
    openedPath = filePath;
  }

  @override
  Future<void> shareVideo({
    required String filePath,
    required String title,
  }) async {
    sharedPath = filePath;
  }

  Future<void> dispose() => _ctrl.close();
}

void main() {
  group('VideoExportService.resolveDimensions', () {
    test('produces even landscape and portrait dimensions for all presets', () {
      for (final preset in VideoExportPreset.values) {
        for (final aspect in VideoAspectPreset.values) {
          final dims = VideoExportService.resolveDimensions(preset, aspect);
          expect(dims.width.isEven, isTrue);
          expect(dims.height.isEven, isTrue);
          if (aspect == VideoAspectPreset.landscape16x9) {
            expect(dims.width, greaterThan(dims.height));
          } else {
            expect(dims.height, greaterThan(dims.width));
          }
        }
      }
    });
  });

  group('VideoExportService.exportSolution', () {
    test('exports MP4 via bridge, saves record to repository, supports open/share/delete', () async {
      final bridge = _FakeVideoExporterBridge();
      final repo = SolutionRepository.inMemory();
      final solution = repo.allSolutions.first;
      final storyboard = SampleStoryboards.all.first.storyboard;

      final service = VideoExportService(
        bridge: bridge,
        exportsDirProvider: () async => 'E:/tmp/exports',
      );

      final events = <VideoExportProgress>[];
      final sub = service.progressStream.listen(events.add);

      final record = await service.exportSolution(
        solution: solution,
        storyboard: storyboard,
        clips: const [
          SceneAudioClip(sceneId: 's1', durationSec: 4.0, filePath: '/tmp/s1.wav'),
          SceneAudioClip(sceneId: 's2', durationSec: 5.0, filePath: '/tmp/s2.wav'),
          SceneAudioClip(sceneId: 's3', durationSec: 3.5),
        ],
        stageUrl: 'http://127.0.0.1:18423/index.html',
        preset: VideoExportPreset.hd720p24,
        aspect: VideoAspectPreset.landscape16x9,
        repository: repo,
      );

      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(bridge.lastWidth, 1280);
      expect(bridge.lastHeight, 720);
      expect(bridge.lastFps, 24);
      expect(bridge.lastOutputPath, endsWith('.mp4'));
      expect(events.length, 2);
      expect(repo.exportedVideos.length, 1);
      expect(record.durationSec, closeTo(12.5, 0.01));

      await service.openVideo(record.filePath);
      expect(bridge.openedPath, record.filePath);

      await service.shareVideo(record.filePath, record.title);
      expect(bridge.sharedPath, record.filePath);

      await repo.deleteExportedVideo(record.id);
      expect(repo.exportedVideos, isEmpty);

      await bridge.dispose();
    });
  });
}
