import 'package:flutter/services.dart';

class DeviceHardwareInfo {
  const DeviceHardwareInfo({
    required this.totalRamMb,
    required this.availRamMb,
    required this.freeStorageMb,
    required this.lowMemory,
    this.supportedAbis = const ['arm64-v8a'],
  });

  final int totalRamMb;
  final int availRamMb;
  final int freeStorageMb;
  final bool lowMemory;
  final List<String> supportedAbis;

  double get totalRamGb => totalRamMb / 1024.0;
  double get availRamGb => availRamMb / 1024.0;
  double get freeStorageGb => freeStorageMb / 1024.0;

  static const DeviceHardwareInfo fallback = DeviceHardwareInfo(
    totalRamMb: 8192,
    availRamMb: 4096,
    freeStorageMb: 12288,
    lowMemory: false,
  );
}

class LoadedModelInfo {
  const LoadedModelInfo({
    required this.loaded,
    required this.backend,
    required this.visionEnabled,
  });

  final bool loaded;
  final String backend;
  final bool visionEnabled;
}

abstract class MediaPipeLlmBridge {
  Future<DeviceHardwareInfo> getDeviceMemoryInfo();

  Future<LoadedModelInfo> loadModel({
    required String modelPath,
    int maxTokens = 2048,
    bool enableVision = true,
    bool useGpu = true,
  });

  Future<String> generateStoryboard({
    required String prompt,
    Uint8List? imageBytes,
    double temperature = 0.2,
    int topK = 40,
  });

  Future<void> unloadModel();

  Future<void> cancelGeneration();
}

class MethodChannelMediaPipeBridge implements MediaPipeLlmBridge {
  static const MethodChannel _channel = MethodChannel(
    'com.sigmath/mediapipe_llm',
  );

  @override
  Future<DeviceHardwareInfo> getDeviceMemoryInfo() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getDeviceMemoryInfo',
      );
      if (raw == null) return DeviceHardwareInfo.fallback;
      return DeviceHardwareInfo(
        totalRamMb: (raw['totalRamMb'] as num?)?.toInt() ?? 8192,
        availRamMb: (raw['availRamMb'] as num?)?.toInt() ?? 4096,
        freeStorageMb: (raw['freeStorageMb'] as num?)?.toInt() ?? 12288,
        lowMemory: (raw['lowMemory'] as bool?) ?? false,
        supportedAbis:
            (raw['supportedAbis'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['arm64-v8a'],
      );
    } on MissingPluginException {
      return DeviceHardwareInfo.fallback;
    } catch (_) {
      return DeviceHardwareInfo.fallback;
    }
  }

  @override
  Future<LoadedModelInfo> loadModel({
    required String modelPath,
    int maxTokens = 2048,
    bool enableVision = true,
    bool useGpu = true,
  }) async {
    final raw = await _channel.invokeMapMethod<String, dynamic>('loadModel', {
      'modelPath': modelPath,
      'maxTokens': maxTokens,
      'enableVision': enableVision,
      'useGpu': useGpu,
    });
    return LoadedModelInfo(
      loaded: (raw?['loaded'] as bool?) ?? true,
      backend: (raw?['backend'] as String?) ?? 'CPU',
      visionEnabled: (raw?['visionEnabled'] as bool?) ?? enableVision,
    );
  }

  @override
  Future<String> generateStoryboard({
    required String prompt,
    Uint8List? imageBytes,
    double temperature = 0.2,
    int topK = 40,
  }) async {
    final res = await _channel.invokeMethod<String>('generateStoryboard', {
      'prompt': prompt,
      'imageBytes': ?imageBytes,
      'temperature': temperature,
      'topK': topK,
    });
    return res ?? '';
  }

  @override
  Future<void> unloadModel() async {
    try {
      await _channel.invokeMethod<bool>('unloadModel');
    } catch (_) {}
  }

  @override
  Future<void> cancelGeneration() async {
    try {
      await _channel.invokeMethod<bool>('cancelGeneration');
    } catch (_) {}
  }
}
