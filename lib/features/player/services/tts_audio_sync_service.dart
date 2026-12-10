import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/storyboard/storyboard_models.dart';

class SceneAudioClip {
  const SceneAudioClip({
    required this.sceneId,
    required this.durationSec,
    this.filePath,
  });

  final String sceneId;
  final double durationSec;
  final String? filePath;

  bool get hasAudio => filePath != null;
}

/// Synthesizes per-scene TTS audio to local WAV files and extracts exact WAV duration
/// so GSAP scene timelines stay locked 1:1 to spoken narration.
class TtsAudioSyncService {
  final FlutterTts _tts = FlutterTts();

  Future<List<SceneAudioClip>> prepareClips({
    required String solutionId,
    required SigmathStoryboard storyboard,
    double speechRate = 0.5,
  }) async {
    final clips = <SceneAudioClip>[];
    Directory? cacheDir;

    try {
      final tempDir = await getTemporaryDirectory();
      cacheDir = Directory(p.join(tempDir.path, 'tts_cache'));
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }

      final langTag = storyboard.language == 'en' ? 'en-US' : 'id-ID';
      await _tts.setLanguage(langTag);
      await _tts.setSpeechRate(speechRate);
      await _tts.setPitch(1.0);
      await _tts.awaitSynthCompletion(true);
    } catch (_) {
      // Fall back cleanly to visual-only timing
      return storyboard.scenes
          .map(
            (s) => SceneAudioClip(
              sceneId: s.id,
              durationSec: s.estimatedDurationSec,
            ),
          )
          .toList();
    }

    for (var i = 0; i < storyboard.scenes.length; i++) {
      final scene = storyboard.scenes[i];
      final fileName = '${solutionId}_${scene.id}_$i.wav';
      final fullPath = p.join(cacheDir.path, fileName);

      String? generatedPath;
      double duration = scene.estimatedDurationSec;

      try {
        final file = File(fullPath);
        if (await file.exists()) {
          await file.delete();
        }
        final result = await _tts
            .synthesizeToFile(scene.narrationSpoken, fullPath, true)
            .timeout(const Duration(seconds: 6));

        // flutter_tts on Android writes into app files or external/cache depending on version;
        // check our target path and fallback standard cache path if needed.
        if (result == 1 && await file.exists() && await file.length() > 44) {
          generatedPath = fullPath;
          final wavSec = await _readWavDurationSeconds(file);
          if (wavSec != null && wavSec >= 0.8) {
            duration = wavSec + 0.35;
          }
        }
      } catch (_) {
        generatedPath = null;
      }

      clips.add(
        SceneAudioClip(
          sceneId: scene.id,
          durationSec: duration,
          filePath: generatedPath,
        ),
      );
    }

    return clips;
  }

  /// Parses standard RIFF/WAVE header (byteRate at offset 28, data chunk size)
  /// to obtain exact audio duration without spinning up extra decoders.
  Future<double?> _readWavDurationSeconds(File file) async {
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length < 44) return null;
      final data = ByteData.sublistView(bytes);
      final byteRate = data.getUint32(28, Endian.little);
      if (byteRate <= 0) return null;

      // Scan chunks starting at byte 12 to find 'data' chunk reliably
      var offset = 12;
      while (offset + 8 <= bytes.length) {
        final id = String.fromCharCodes(bytes.sublist(offset, offset + 4));
        final chunkSize = data.getUint32(offset + 4, Endian.little);
        if (id == 'data') {
          return chunkSize / byteRate;
        }
        offset += 8 + chunkSize;
      }
      return (bytes.length - 44) / byteRate;
    } catch (_) {
      return null;
    }
  }

  Future<void> dispose() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
