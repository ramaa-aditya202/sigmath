import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mediapipe_llm_channel.dart';
import 'offline_model_catalog.dart';

enum ModelInstallState {
  notInstalled,
  downloading,
  paused,
  verifying,
  installed,
  error,
}

enum RamCompatibility {
  optimal,
  tight,
  insufficient,
}

class ModelStatus {
  const ModelStatus({
    required this.spec,
    required this.state,
    this.localPath,
    this.downloadedBytes = 0,
    this.totalBytes = 0,
    this.speedBytesPerSec = 0,
    this.errorMessage,
    this.sha256Verified = false,
  });

  final OfflineModelSpec spec;
  final ModelInstallState state;
  final String? localPath;
  final int downloadedBytes;
  final int totalBytes;
  final double speedBytesPerSec;
  final String? errorMessage;
  final bool sha256Verified;

  double get progress {
    if (state == ModelInstallState.installed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  ModelStatus copyWith({
    ModelInstallState? state,
    String? localPath,
    bool clearLocalPath = false,
    int? downloadedBytes,
    int? totalBytes,
    double? speedBytesPerSec,
    String? errorMessage,
    bool clearError = false,
    bool? sha256Verified,
  }) {
    return ModelStatus(
      spec: spec,
      state: state ?? this.state,
      localPath: clearLocalPath ? null : (localPath ?? this.localPath),
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sha256Verified: sha256Verified ?? this.sha256Verified,
    );
  }
}

class _DownloadSignal {
  bool paused = false;
  bool cancelled = false;
  HttpClient? client;
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

class ModelManagerStore extends ChangeNotifier {
  ModelManagerStore({
    required SharedPreferences this._prefs,
    FlutterSecureStorage? secureStorage,
    MediaPipeLlmBridge? bridge,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
       _bridge = bridge ?? MethodChannelMediaPipeBridge(),
       _inMemory = false {
    _initEmptyStatuses();
  }

  ModelManagerStore.inMemory({
    DeviceHardwareInfo hardwareInfo = DeviceHardwareInfo.fallback,
    String? installedModelId,
    String? installedPath,
    bool preferGpu = true,
  }) : _prefs = null,
       _secureStorage = null,
       _bridge = MethodChannelMediaPipeBridge(),
       _inMemory = true {
    _hardwareInfo = hardwareInfo;
    _preferGpu = preferGpu;
    _initEmptyStatuses();
    if (installedModelId != null && _statuses.containsKey(installedModelId)) {
      final path = installedPath ?? '/data/local/tmp/$installedModelId.task';
      final spec = _statuses[installedModelId]!.spec;
      _statuses[installedModelId] = ModelStatus(
        spec: spec,
        state: ModelInstallState.installed,
        localPath: path,
        downloadedBytes: spec.expectedSizeMb * 1024 * 1024,
        totalBytes: spec.expectedSizeMb * 1024 * 1024,
      );
      _activeModelId = installedModelId;
    }
    _initialized = true;
  }

  static const _kActiveModelIdKey = 'sigmath_offline_active_model_id';
  static const _kPreferGpuKey = 'sigmath_offline_prefer_gpu';
  static const _kCustomPathsPrefix = 'sigmath_offline_path_';
  static const _kHfTokenSecure = 'sigmath_secure_hf_token';

  final SharedPreferences? _prefs;
  final FlutterSecureStorage? _secureStorage;
  final MediaPipeLlmBridge _bridge;
  final bool _inMemory;

  final Map<String, ModelStatus> _statuses = {};
  final Map<String, _DownloadSignal> _activeSignals = {};

  DeviceHardwareInfo _hardwareInfo = DeviceHardwareInfo.fallback;
  String? _activeModelId;
  bool _preferGpu = true;
  String _hfToken = '';
  String? _modelsDirPath;
  bool _initialized = false;

  DeviceHardwareInfo get hardwareInfo => _hardwareInfo;
  String? get activeModelId => _activeModelId;
  bool get preferGpu => _preferGpu;
  String get hfToken => _hfToken;
  bool get hasHfToken => _hfToken.trim().isNotEmpty;
  bool get isInitialized => _initialized;

  List<ModelStatus> get models =>
      OfflineModelCatalog.all.map((s) => _statuses[s.id]!).toList();

  ModelStatus? get activeModelStatus =>
      _activeModelId != null ? _statuses[_activeModelId] : null;

  bool get hasInstalledModel =>
      _statuses.values.any((s) => s.state == ModelInstallState.installed);

  String? get activeInstalledModelPath {
    final active = activeModelStatus;
    if (active != null && active.state == ModelInstallState.installed) {
      return active.localPath;
    }
    for (final s in _statuses.values) {
      if (s.state == ModelInstallState.installed && s.localPath != null) {
        return s.localPath;
      }
    }
    return null;
  }

  void _initEmptyStatuses() {
    for (final spec in OfflineModelCatalog.all) {
      _statuses[spec.id] = ModelStatus(
        spec: spec,
        state: ModelInstallState.notInstalled,
        totalBytes: spec.expectedSizeMb * 1024 * 1024,
      );
    }
  }

  RamCompatibility ramAdvisoryFor(OfflineModelSpec spec) {
    final gb = _hardwareInfo.totalRamGb;
    if (gb >= spec.recommendedRamGb) return RamCompatibility.optimal;
    if (gb >= spec.minRamGb) return RamCompatibility.tight;
    return RamCompatibility.insufficient;
  }

  bool hasEnoughStorageFor(OfflineModelSpec spec) {
    return _hardwareInfo.freeStorageMb >= spec.expectedSizeMb + 512;
  }

  Future<void> initialize() async {
    if (_initialized || _inMemory) return;
    _hardwareInfo = await _bridge.getDeviceMemoryInfo();
    _preferGpu = _prefs?.getBool(_kPreferGpuKey) ?? true;
    _activeModelId = _prefs?.getString(_kActiveModelIdKey);

    try {
      _hfToken = (await _secureStorage?.read(key: _kHfTokenSecure)) ?? '';
    } catch (_) {
      _hfToken = '';
    }

    final supportDir = await getApplicationSupportDirectory();
    final modelsDir = Directory(p.join(supportDir.path, 'models'));
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true);
    }
    _modelsDirPath = modelsDir.path;

    await refreshInstalledStates();
    _initialized = true;
    notifyListeners();
  }

  Future<void> refreshInstalledStates() async {
    if (_inMemory) return;
    _hardwareInfo = await _bridge.getDeviceMemoryInfo();

    for (final spec in OfflineModelCatalog.all) {
      final current = _statuses[spec.id]!;
      if (current.state == ModelInstallState.downloading ||
          current.state == ModelInstallState.verifying) {
        continue;
      }

      final customPath = _prefs?.getString('$_kCustomPathsPrefix${spec.id}');
      final defaultPath = p.join(_modelsDirPath ?? '', spec.fileName);
      final targetPath = (customPath != null && customPath.isNotEmpty)
          ? customPath
          : defaultPath;

      final finalFile = File(targetPath);
      if (await finalFile.exists() && await finalFile.length() > 1024) {
        final size = await finalFile.length();
        _statuses[spec.id] = current.copyWith(
          state: ModelInstallState.installed,
          localPath: targetPath,
          downloadedBytes: size,
          totalBytes: size,
          clearError: true,
        );
        _activeModelId ??= spec.id;
      } else {
        final partFile = File('$defaultPath.part');
        if (await partFile.exists() && await partFile.length() > 0) {
          final partLen = await partFile.length();
          _statuses[spec.id] = current.copyWith(
            state: ModelInstallState.paused,
            clearLocalPath: true,
            downloadedBytes: partLen,
            clearError: true,
          );
        } else {
          _statuses[spec.id] = current.copyWith(
            state: ModelInstallState.notInstalled,
            clearLocalPath: true,
            downloadedBytes: 0,
            totalBytes: spec.expectedSizeMb * 1024 * 1024,
            clearError: true,
          );
        }
      }
    }
    notifyListeners();
  }

  Future<void> setPreferGpu(bool value) async {
    _preferGpu = value;
    if (!_inMemory) {
      await _prefs?.setBool(_kPreferGpuKey, value);
    }
    notifyListeners();
  }

  Future<void> saveHfToken(String token) async {
    _hfToken = token.trim();
    if (!_inMemory) {
      if (_hfToken.isEmpty) {
        await _secureStorage?.delete(key: _kHfTokenSecure);
      } else {
        await _secureStorage?.write(key: _kHfTokenSecure, value: _hfToken);
      }
    }
    notifyListeners();
  }

  Future<void> setActiveModel(String modelId) async {
    final st = _statuses[modelId];
    if (st == null || st.state != ModelInstallState.installed) return;
    _activeModelId = modelId;
    if (!_inMemory) {
      await _prefs?.setString(_kActiveModelIdKey, modelId);
    }
    notifyListeners();
  }

  Future<void> registerLocalModelPath(String modelId, String filePath) async {
    final spec = OfflineModelCatalog.findById(modelId);
    if (spec == null) {
      throw ArgumentError('Unknown model id: $modelId');
    }
    final cleanPath = filePath.trim();
    if (cleanPath.isEmpty) {
      throw const FileSystemException('Path file model tidak boleh kosong.');
    }

    if (!_inMemory) {
      final file = File(cleanPath);
      if (!await file.exists()) {
        throw FileSystemException('File model tidak ditemukan', cleanPath);
      }
      final len = await file.length();
      if (len < 1024) {
        throw FileSystemException('File model tidak valid atau kosong', cleanPath);
      }
      await _prefs?.setString('$_kCustomPathsPrefix$modelId', cleanPath);
      _statuses[modelId] = _statuses[modelId]!.copyWith(
        state: ModelInstallState.installed,
        localPath: cleanPath,
        downloadedBytes: len,
        totalBytes: len,
        clearError: true,
      );
    } else {
      _statuses[modelId] = _statuses[modelId]!.copyWith(
        state: ModelInstallState.installed,
        localPath: cleanPath,
        clearError: true,
      );
    }

    _activeModelId = modelId;
    if (!_inMemory) {
      await _prefs?.setString(_kActiveModelIdKey, modelId);
    }
    notifyListeners();
  }

  Future<void> startDownload(
    String modelId, {
    String? customUrl,
  }) async {
    final current = _statuses[modelId];
    if (current == null || _inMemory) return;
    if (current.state == ModelInstallState.downloading) return;

    await refreshInstalledStates();
    if (!hasEnoughStorageFor(current.spec)) {
      _statuses[modelId] = current.copyWith(
        state: ModelInstallState.error,
        errorMessage:
            'Ruang penyimpanan tersisa (${_hardwareInfo.freeStorageGb.toStringAsFixed(1)} GB) kurang dari kebutuhan model.',
      );
      notifyListeners();
      return;
    }

    final urlStr = (customUrl != null && customUrl.trim().isNotEmpty)
        ? customUrl.trim()
        : current.spec.defaultDownloadUrl;
    final defaultPath = p.join(_modelsDirPath!, current.spec.fileName);
    final partFile = File('$defaultPath.part');
    final finalFile = File(defaultPath);

    final signal = _DownloadSignal();
    _activeSignals[modelId] = signal;

    IOSink? sink;
    final client = HttpClient();
    signal.client = client;

    try {
      var existingBytes = await partFile.exists() ? await partFile.length() : 0;

      _statuses[modelId] = current.copyWith(
        state: ModelInstallState.downloading,
        downloadedBytes: existingBytes,
        speedBytesPerSec: 0,
        clearError: true,
      );
      notifyListeners();

      final req = await client.getUrl(Uri.parse(urlStr));
      if (existingBytes > 0) {
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$existingBytes-');
      }
      if (_hfToken.isNotEmpty) {
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_hfToken');
      }

      final res = await req.close();

      if (res.statusCode == 401 || res.statusCode == 403) {
        throw const HttpException(
          'Unduhan ditolak (401/403). Model Gemma 3n di Hugging Face memerlukan Token HF atau URL cermin langsung.',
        );
      }
      if (res.statusCode == 416 && existingBytes > 0) {
        // Range not satisfiable -> likely already downloaded completely; proceed to verify
      } else if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException('HTTP ${res.statusCode} saat mengunduh model.');
      } else {
        final isResume = res.statusCode == HttpStatus.partialContent;
        if (!isResume && existingBytes > 0) {
          existingBytes = 0;
        }
        final contentLen = res.contentLength;
        final totalBytes = contentLen > 0
            ? existingBytes + contentLen
            : (current.spec.expectedSizeMb * 1024 * 1024);

        sink = partFile.openWrite(
          mode: isResume ? FileMode.append : FileMode.write,
        );

        var downloaded = existingBytes;
        var windowBytes = 0;
        var lastTick = DateTime.now();

        await for (final chunk in res) {
          if (signal.paused || signal.cancelled) break;
          sink.add(chunk);
          downloaded += chunk.length;
          windowBytes += chunk.length;

          final now = DateTime.now();
          final elapsedMs = now.difference(lastTick).inMilliseconds;
          if (elapsedMs >= 450) {
            final speed = windowBytes / (elapsedMs / 1000.0);
            windowBytes = 0;
            lastTick = now;
            _statuses[modelId] = _statuses[modelId]!.copyWith(
              state: ModelInstallState.downloading,
              downloadedBytes: downloaded,
              totalBytes: totalBytes,
              speedBytesPerSec: speed,
            );
            notifyListeners();
          }
        }

        await sink.flush();
        await sink.close();
        sink = null;

        if (signal.cancelled) {
          if (await partFile.exists()) await partFile.delete();
          _statuses[modelId] = ModelStatus(
            spec: current.spec,
            state: ModelInstallState.notInstalled,
            totalBytes: current.spec.expectedSizeMb * 1024 * 1024,
          );
          notifyListeners();
          return;
        }

        if (signal.paused) {
          _statuses[modelId] = _statuses[modelId]!.copyWith(
            state: ModelInstallState.paused,
            downloadedBytes: downloaded,
            totalBytes: totalBytes,
            speedBytesPerSec: 0,
          );
          notifyListeners();
          return;
        }
      }

      // Verify file & SHA-256
      _statuses[modelId] = _statuses[modelId]!.copyWith(
        state: ModelInstallState.verifying,
        speedBytesPerSec: 0,
      );
      notifyListeners();

      final verified = await _verifyChecksum(
        partFile,
        current.spec.expectedSha256,
      );
      if (!verified) {
        if (await partFile.exists()) await partFile.delete();
        throw const HttpException('Verifikasi checksum SHA-256 gagal.');
      }

      if (await finalFile.exists()) await finalFile.delete();
      await partFile.rename(finalFile.path);
      final finalSize = await finalFile.length();
      await _prefs?.remove('$_kCustomPathsPrefix$modelId');

      _statuses[modelId] = ModelStatus(
        spec: current.spec,
        state: ModelInstallState.installed,
        localPath: finalFile.path,
        downloadedBytes: finalSize,
        totalBytes: finalSize,
        sha256Verified: true,
      );

      _activeModelId ??= modelId;
      await _prefs?.setString(_kActiveModelIdKey, _activeModelId!);
      notifyListeners();
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      if (!signal.paused && !signal.cancelled) {
        _statuses[modelId] = _statuses[modelId]!.copyWith(
          state: ModelInstallState.error,
          speedBytesPerSec: 0,
          errorMessage: e.toString(),
        );
        notifyListeners();
      }
    } finally {
      _activeSignals.remove(modelId);
      client.close(force: true);
    }
  }

  Future<bool> _verifyChecksum(File file, String? expectedHex) async {
    if (!await file.exists() || await file.length() <= 0) return false;
    if (expectedHex == null || expectedHex.trim().isEmpty) return true;

    final out = _DigestSink();
    final input = sha256.startChunkedConversion(out);
    await for (final chunk in file.openRead()) {
      input.add(chunk);
    }
    input.close();
    final actual = out.value?.toString().toLowerCase() ?? '';
    return actual == expectedHex.trim().toLowerCase();
  }

  void pauseDownload(String modelId) {
    final sig = _activeSignals[modelId];
    if (sig != null) {
      sig.paused = true;
      sig.client?.close(force: true);
    }
  }

  void cancelDownload(String modelId) {
    final sig = _activeSignals[modelId];
    if (sig != null) {
      sig.cancelled = true;
      sig.client?.close(force: true);
    }
  }

  Future<void> deleteModel(String modelId) async {
    cancelDownload(modelId);
    final st = _statuses[modelId];
    if (st == null) return;

    if (!_inMemory) {
      if (st.localPath != null) {
        final f = File(st.localPath!);
        if (await f.exists()) await f.delete();
      }
      if (_modelsDirPath != null) {
        final defFile = File(p.join(_modelsDirPath!, st.spec.fileName));
        if (await defFile.exists()) await defFile.delete();
        final partFile = File('${defFile.path}.part');
        if (await partFile.exists()) await partFile.delete();
      }
      await _prefs?.remove('$_kCustomPathsPrefix$modelId');
    }

    _statuses[modelId] = ModelStatus(
      spec: st.spec,
      state: ModelInstallState.notInstalled,
      totalBytes: st.spec.expectedSizeMb * 1024 * 1024,
    );

    if (_activeModelId == modelId) {
      _activeModelId = null;
      for (final other in _statuses.values) {
        if (other.state == ModelInstallState.installed) {
          _activeModelId = other.spec.id;
          break;
        }
      }
      if (!_inMemory) {
        if (_activeModelId != null) {
          await _prefs?.setString(_kActiveModelIdKey, _activeModelId!);
        } else {
          await _prefs?.remove(_kActiveModelIdKey);
        }
      }
    }
    notifyListeners();
  }
}
