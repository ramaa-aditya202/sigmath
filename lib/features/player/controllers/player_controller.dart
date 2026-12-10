import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/storyboard/storyboard_models.dart';
import '../../../data/solution_repository.dart';
import '../services/tts_audio_sync_service.dart';

/// Coordinates WebView GSAP timeline, per-scene TTS WAV audio playback,
/// scrubbing, scene jumping, and playback speed.
class PlayerController extends ChangeNotifier {
  PlayerController({
    required this.solution,
    required this.speechRate,
  }) : storyboard = solution.storyboard;

  final SolutionRecord solution;
  final SigmathStoryboard storyboard;
  final double speechRate;

  final TtsAudioSyncService _ttsService = TtsAudioSyncService();
  final AudioPlayer _audioPlayer = AudioPlayer();

  WebViewController? _webController;
  StreamSubscription<Duration>? _audioPosSub;
  StreamSubscription<PlayerState>? _audioStateSub;

  List<SceneAudioClip> _clips = [];
  List<double> _sceneStarts = [];
  List<double> _sceneEnds = [];

  bool _isPreparing = true;
  bool _engineReady = false;
  bool _storyboardLoaded = false;
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isScrubbing = false;
  bool _isFullscreen = false;
  bool _audioAvailable = false;

  double _progress = 0.0;
  double _currentTime = 0.0;
  double _totalDuration = 1.0;
  double _playbackSpeed = 1.0;
  int _currentSceneIndex = 0;
  int? _activeAudioScene;
  bool _disposed = false;

  bool get isPreparing => _isPreparing;
  bool get isPlaying => _isPlaying;
  bool get isMuted => _isMuted;
  bool get isFullscreen => _isFullscreen;
  bool get audioAvailable => _audioAvailable;
  double get progress => _progress.clamp(0.0, 1.0);
  double get currentTime => _currentTime;
  double get totalDuration => _totalDuration;
  double get playbackSpeed => _playbackSpeed;
  int get currentSceneIndex => _currentSceneIndex;
  List<double> get sceneStarts => List.unmodifiable(_sceneStarts);
  List<SceneAudioClip> get clips => List.unmodifiable(_clips);

  StoryboardScene get currentScene =>
      storyboard.scenes[_currentSceneIndex.clamp(0, storyboard.scenes.length - 1)];

  Future<void> initializeAudio() async {
    _isPreparing = true;
    notifyListeners();

    _clips = await _ttsService.prepareClips(
      solutionId: solution.id,
      storyboard: storyboard,
      speechRate: speechRate,
    );

    if (_disposed) return;

    _audioAvailable = _clips.any((c) => c.hasAudio);
    _sceneStarts = [];
    _sceneEnds = [];
    var cursor = 0.0;
    for (final clip in _clips) {
      final dur = clip.durationSec < 1.8 ? 1.8 : clip.durationSec;
      _sceneStarts.add(cursor);
      cursor += dur;
      _sceneEnds.add(cursor);
    }
    _totalDuration = cursor > 0 ? cursor : storyboard.totalEstimatedDurationSec;
    _isPreparing = false;
    notifyListeners();

    await _tryInjectStoryboard();
  }

  void attachWebView(WebViewController controller) {
    _webController = controller;
    if (_engineReady) {
      _tryInjectStoryboard();
    }
  }

  void handleBridgeMessage(String rawMessage) {
    if (_disposed) return;
    try {
      final decoded = jsonDecode(rawMessage);
      if (decoded is! Map) return;
      final event = decoded['event']?.toString();
      final payload = decoded['payload'];

      switch (event) {
        case 'onEngineReady':
          _engineReady = true;
          _tryInjectStoryboard();
          break;
        case 'onTimelineUpdate':
          if (_isScrubbing || payload is! Map) return;
          _progress = (payload['progress'] as num?)?.toDouble() ?? _progress;
          _currentTime =
              (payload['currentTime'] as num?)?.toDouble() ?? _currentTime;
          final total = (payload['totalDuration'] as num?)?.toDouble();
          if (total != null && total > 0) _totalDuration = total;
          final idx = (payload['sceneIndex'] as num?)?.toInt();
          if (idx != null && idx >= 0 && idx < storyboard.scenes.length) {
            _currentSceneIndex = idx;
          }
          notifyListeners();
          break;
        case 'onSceneChange':
          if (payload is! Map) return;
          final idx = (payload['sceneIndex'] as num?)?.toInt() ?? 0;
          if (idx >= 0 && idx < storyboard.scenes.length) {
            _currentSceneIndex = idx;
            notifyListeners();
            if (_isPlaying && !_isScrubbing) {
              _playAudioForScene(idx, offsetSec: 0);
            }
          }
          break;
        case 'onTimelineComplete':
          _isPlaying = false;
          _progress = 1.0;
          _currentTime = _totalDuration;
          _audioPlayer.stop();
          notifyListeners();
          break;
      }
    } catch (_) {
      // Ignore malformed bridge messages
    }
  }

  Future<void> _tryInjectStoryboard() async {
    if (_disposed || !_engineReady || _isPreparing || _webController == null) {
      return;
    }
    if (_storyboardLoaded) return;
    _storyboardLoaded = true;

    final sbJson = jsonEncode(storyboard.toJson());
    final durations = jsonEncode(
      _clips.map((c) => c.durationSec < 1.8 ? 1.8 : c.durationSec).toList(),
    );

    await _webController!.runJavaScript(
      'window.SigmathEngine.loadStoryboard($sbJson, $durations);',
    );
    await _webController!.runJavaScript(
      'window.SigmathEngine.setTimeScale($_playbackSpeed);',
    );
    notifyListeners();
  }

  Future<void> togglePlayPause() async {
    if (!_storyboardLoaded || _webController == null) return;
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    if (!_storyboardLoaded || _webController == null) return;
    if (_progress >= 0.995) {
      await seekToProgress(0);
    }
    _isPlaying = true;
    notifyListeners();
    await _webController!.runJavaScript('window.SigmathEngine.play();');
    final sceneOffset = (_currentTime - _sceneStart(_currentSceneIndex)).clamp(
      0.0,
      double.infinity,
    );
    await _playAudioForScene(_currentSceneIndex, offsetSec: sceneOffset);
  }

  Future<void> pause() async {
    _isPlaying = false;
    notifyListeners();
    await _webController?.runJavaScript('window.SigmathEngine.pause();');
    await _audioPlayer.pause();
  }

  void beginScrub() {
    _isScrubbing = true;
  }

  Future<void> updateScrub(double progress) async {
    final p = progress.clamp(0.0, 1.0);
    _progress = p;
    _currentTime = p * _totalDuration;
    _currentSceneIndex = _sceneIndexForTime(_currentTime);
    notifyListeners();
    await _webController?.runJavaScript('window.SigmathEngine.seekProgress($p);');
  }

  Future<void> endScrub(double progress) async {
    await updateScrub(progress);
    _isScrubbing = false;
    if (_isPlaying) {
      final offset = (_currentTime - _sceneStart(_currentSceneIndex)).clamp(
        0.0,
        double.infinity,
      );
      await _playAudioForScene(_currentSceneIndex, offsetSec: offset);
    }
  }

  Future<void> seekToProgress(double progress) async {
    beginScrub();
    await endScrub(progress);
  }

  Future<void> jumpToScene(int index) async {
    if (index < 0 || index >= storyboard.scenes.length) return;
    _currentSceneIndex = index;
    _currentTime = _sceneStart(index);
    _progress = _totalDuration > 0 ? (_currentTime / _totalDuration) : 0;
    notifyListeners();
    await _webController?.runJavaScript('window.SigmathEngine.jumpToScene($index);');
    if (_isPlaying) {
      await _playAudioForScene(index, offsetSec: 0);
    } else {
      await _audioPlayer.stop();
      _activeAudioScene = null;
    }
  }

  Future<void> cycleSpeed() async {
    const speeds = [0.75, 1.0, 1.5, 2.0];
    final idx = speeds.indexOf(_playbackSpeed);
    _playbackSpeed = speeds[(idx + 1) % speeds.length];
    notifyListeners();
    await _webController?.runJavaScript(
      'window.SigmathEngine.setTimeScale($_playbackSpeed);',
    );
    try {
      await _audioPlayer.setSpeed(_playbackSpeed);
    } catch (_) {}
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    notifyListeners();
    try {
      await _audioPlayer.setVolume(_isMuted ? 0.0 : 1.0);
    } catch (_) {}
  }

  void toggleFullscreen() {
    _isFullscreen = !_isFullscreen;
    notifyListeners();
  }

  Future<void> _playAudioForScene(int index, {required double offsetSec}) async {
    if (_disposed || index < 0 || index >= _clips.length) return;
    final clip = _clips[index];
    if (!clip.hasAudio || clip.filePath == null) {
      await _audioPlayer.stop();
      _activeAudioScene = null;
      return;
    }
    try {
      if (_activeAudioScene != index) {
        _activeAudioScene = index;
        await _audioPlayer.setFilePath(clip.filePath!);
      }
      await _audioPlayer.setVolume(_isMuted ? 0.0 : 1.0);
      await _audioPlayer.setSpeed(_playbackSpeed);
      final seekDur = Duration(milliseconds: (offsetSec * 1000).round());
      await _audioPlayer.seek(seekDur);
      unawaited(_audioPlayer.play());
    } catch (_) {
      // Ignore audio errors so visual timeline keeps playing smoothly
    }
  }

  double _sceneStart(int idx) {
    if (idx < 0 || idx >= _sceneStarts.length) return 0;
    return _sceneStarts[idx];
  }

  int _sceneIndexForTime(double timeSec) {
    for (var i = _sceneStarts.length - 1; i >= 0; i--) {
      if (timeSec >= _sceneStarts[i] - 0.02) return i;
    }
    return 0;
  }

  @override
  void dispose() {
    _disposed = true;
    _audioPosSub?.cancel();
    _audioStateSub?.cancel();
    _audioPlayer.dispose();
    _ttsService.dispose();
    // Clean up temporary WAV cache files
    for (final clip in _clips) {
      if (clip.filePath != null) {
        try {
          final f = File(clip.filePath!);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
    super.dispose();
  }
}
