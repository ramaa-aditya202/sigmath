import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/settings/app_settings_controller.dart';
import '../../../core/storyboard/storyboard_models.dart';
import '../../../data/solution_repository.dart';
import '../../player/services/tts_audio_sync_service.dart';

class VideoExportProgress {
  const VideoExportProgress({
    required this.stage,
    required this.progress,
    this.currentFrame = 0,
    this.totalFrames = 0,
  });

  final String stage;
  final double progress;
  final int currentFrame;
  final int totalFrames;
}

class VideoExportResult {
  const VideoExportResult({
    required this.filePath,
    this.galleryUri,
    required this.resolution,
    required this.durationSec,
    required this.fileSizeBytes,
  });

  final String filePath;
  final String? galleryUri;
  final String resolution;
  final double durationSec;
  final int fileSizeBytes;
}

class VideoDimensions {
  const VideoDimensions({
    required this.width,
    required this.height,
    required this.fps,
  });

  final int width;
  final int height;
  final int fps;
}

abstract class VideoExporterBridge {
  Stream<VideoExportProgress> get progressStream;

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
  });

  Future<void> cancelExport();

  Future<void> shareVideo({required String filePath, required String title});

  Future<void> openVideo({required String filePath});
}

class MethodChannelVideoExporterBridge implements VideoExporterBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.sigmath/video_exporter',
  );
  static const EventChannel _progressChannel = EventChannel(
    'com.sigmath/video_exporter_progress',
  );

  @override
  Stream<VideoExportProgress> get progressStream {
    return _progressChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        return VideoExportProgress(
          stage: event['stage']?.toString() ?? 'rendering',
          progress: (event['progress'] as num?)?.toDouble() ?? 0.0,
          currentFrame: (event['currentFrame'] as num?)?.toInt() ?? 0,
          totalFrames: (event['totalFrames'] as num?)?.toInt() ?? 0,
        );
      }
      return const VideoExportProgress(stage: 'rendering', progress: 0.0);
    });
  }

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
    final res = await _channel.invokeMapMethod<String, dynamic>('startExport', {
      'stageUrl': stageUrl,
      'storyboardJson': storyboardJson,
      'sceneDurationsSec': sceneDurationsSec,
      'audioWavPaths': audioWavPaths,
      'width': width,
      'height': height,
      'fps': fps,
      'outputPath': outputPath,
      'title': title,
    });

    if (res == null) {
      throw PlatformException(
        code: 'EMPTY_RESULT',
        message: 'Video exporter returned null.',
      );
    }

    return VideoExportResult(
      filePath: res['filePath']?.toString() ?? outputPath,
      galleryUri: res['galleryUri']?.toString(),
      resolution: res['resolution']?.toString() ?? '${width}x$height',
      durationSec: (res['durationSec'] as num?)?.toDouble() ?? 0.0,
      fileSizeBytes: (res['fileSizeBytes'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> cancelExport() async {
    try {
      await _channel.invokeMethod<bool>('cancelExport');
    } catch (_) {}
  }

  @override
  Future<void> shareVideo({
    required String filePath,
    required String title,
  }) async {
    await _channel.invokeMethod<bool>('shareVideo', {
      'filePath': filePath,
      'title': title,
    });
  }

  @override
  Future<void> openVideo({required String filePath}) async {
    await _channel.invokeMethod<bool>('openVideo', {
      'filePath': filePath,
    });
  }
}

class VideoExportService {
  VideoExportService({
    VideoExporterBridge? bridge,
    this.exportsDirProvider,
  }) : _bridge = bridge ?? MethodChannelVideoExporterBridge();

  final VideoExporterBridge _bridge;
  final Future<String> Function()? exportsDirProvider;

  Stream<VideoExportProgress> get progressStream => _bridge.progressStream;

  static VideoDimensions resolveDimensions(
    VideoExportPreset preset,
    VideoAspectPreset aspect,
  ) {
    final isLandscape = aspect == VideoAspectPreset.landscape16x9;
    return switch (preset) {
      VideoExportPreset.hd720p24 => VideoDimensions(
        width: isLandscape ? 1280 : 720,
        height: isLandscape ? 720 : 1280,
        fps: 24,
      ),
      VideoExportPreset.hd720p30 => VideoDimensions(
        width: isLandscape ? 1280 : 720,
        height: isLandscape ? 720 : 1280,
        fps: 30,
      ),
      VideoExportPreset.fhd1080p30 => VideoDimensions(
        width: isLandscape ? 1920 : 1080,
        height: isLandscape ? 1080 : 1920,
        fps: 30,
      ),
    };
  }

  Future<ExportedVideoRecord> exportSolution({
    required SolutionRecord solution,
    required SigmathStoryboard storyboard,
    required List<SceneAudioClip> clips,
    required String stageUrl,
    required VideoExportPreset preset,
    required VideoAspectPreset aspect,
    required SolutionRepository repository,
  }) async {
    final dims = resolveDimensions(preset, aspect);
    final dirPath = await _resolveExportsDir();
    final safeSlug = solution.title
        .replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final trimmedSlug = safeSlug.length > 24
        ? safeSlug.substring(0, 24)
        : (safeSlug.isEmpty ? 'sigmath' : safeSlug);
    final fileName =
        '${trimmedSlug}_${DateTime.now().millisecondsSinceEpoch}.mp4';
    final outputPath = p.join(dirPath, fileName);

    final durations = clips.isNotEmpty
        ? clips.map((c) => c.durationSec < 1.8 ? 1.8 : c.durationSec).toList()
        : storyboard.scenes.map((s) => s.estimatedDurationSec).toList();
    final wavPaths = clips.isNotEmpty
        ? clips.map((c) => c.filePath).toList()
        : List<String?>.filled(storyboard.scenes.length, null);

    final exportRes = await _bridge.startExport(
      stageUrl: stageUrl,
      storyboardJson: jsonEncode(storyboard.toJson()),
      sceneDurationsSec: durations,
      audioWavPaths: wavPaths,
      width: dims.width,
      height: dims.height,
      fps: dims.fps,
      outputPath: outputPath,
      title: solution.title,
    );

    final record = ExportedVideoRecord(
      id: 'vid_${DateTime.now().millisecondsSinceEpoch}',
      solutionId: solution.id,
      title: solution.title,
      filePath: exportRes.filePath,
      resolution: exportRes.resolution,
      durationSec: exportRes.durationSec,
      fileSizeBytes: exportRes.fileSizeBytes,
      createdAt: DateTime.now(),
    );

    await repository.saveExportedVideo(record);
    return record;
  }

  Future<String> _resolveExportsDir() async {
    if (exportsDirProvider != null) {
      return exportsDirProvider!();
    }
    final appDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(appDir.path, 'exports'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  Future<void> cancelExport() => _bridge.cancelExport();

  Future<void> shareVideo(String filePath, String title) =>
      _bridge.shareVideo(filePath: filePath, title: title);

  Future<void> openVideo(String filePath) =>
      _bridge.openVideo(filePath: filePath);
}
