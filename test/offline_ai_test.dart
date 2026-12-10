import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sigmath/core/ai/ai_config_store.dart';
import 'package:sigmath/core/ai/ai_provider.dart';
import 'package:sigmath/core/ai/ai_solver_service.dart';
import 'package:sigmath/core/ai/offline/mediapipe_llm_channel.dart';
import 'package:sigmath/core/ai/offline/model_manager_store.dart';
import 'package:sigmath/core/ai/offline/offline_model_catalog.dart';
import 'package:sigmath/core/ai/providers/mediapipe_gemma_provider.dart';
import 'package:sigmath/data/solution_repository.dart';

class _FakeMediaPipeBridge implements MediaPipeLlmBridge {
  _FakeMediaPipeBridge({this.shouldThrowOnGenerate = false});

  final bool shouldThrowOnGenerate;
  final List<String> calls = [];
  Uint8List? lastImageBytes;
  String? lastPrompt;

  @override
  Future<void> cancelGeneration() async {
    calls.add('cancelGeneration');
  }

  @override
  Future<String> generateStoryboard({
    required String prompt,
    Uint8List? imageBytes,
    double temperature = 0.2,
    int topK = 40,
  }) async {
    calls.add('generateStoryboard');
    lastPrompt = prompt;
    lastImageBytes = imageBytes;
    if (shouldThrowOnGenerate) {
      throw StateError('Simulated OOM or inference failure');
    }
    return r'''
    ```json
    {
      "version": 1,
      "title": "Persamaan Linear Satu Variabel",
      "topic": "algebra",
      "language": "id",
      "layout": "equation_only",
      "scenes": [
        {
          "id": "s1",
          "title": "Langkah Pertama",
          "narration_spoken": "Pindahkan empat ke kanan sehingga tiga x sama dengan dua belas.",
          "display_caption": "3x = 12",
          "actions": [
            { "type": "show_equation", "latex": "3x + 4 = 16" },
            { "type": "final_answer", "latex": "x = \frac{12}{3} = 4" }
          ]
        }
      ]
    }
    ```
    ''';
  }

  @override
  Future<DeviceHardwareInfo> getDeviceMemoryInfo() async {
    calls.add('getDeviceMemoryInfo');
    return DeviceHardwareInfo.fallback;
  }

  @override
  Future<LoadedModelInfo> loadModel({
    required String modelPath,
    int maxTokens = 2048,
    bool enableVision = true,
    bool useGpu = true,
  }) async {
    calls.add('loadModel:$modelPath:vision=$enableVision:gpu=$useGpu');
    return LoadedModelInfo(
      loaded: true,
      backend: useGpu ? 'GPU' : 'CPU',
      visionEnabled: enableVision,
    );
  }

  @override
  Future<void> unloadModel() async {
    calls.add('unloadModel');
  }
}

void main() {
  group('MediaPipeGemmaProvider', () {
    test('loads model, runs multimodal inference, parses JSON, and strictly unloads RAM', () async {
      final bridge = _FakeMediaPipeBridge();
      final provider = MediaPipeGemmaProvider(
        bridge: bridge,
        modelPath: '/data/local/tmp/gemma-3n-e2b-it.task',
        modelName: 'Gemma 3n E2B',
        preferGpu: true,
        validateFileExists: false,
      );

      final stages = <AiSolveStage>[];
      final result = await provider.solve(
        AiSolveRequest(
          problemText: '3x + 4 = 16',
          imageBytes: Uint8List.fromList([137, 80, 78, 71]),
          language: 'id',
        ),
        onStage: stages.add,
      );

      expect(result.storyboard.title, 'Persamaan Linear Satu Variabel');
      expect(
        result.storyboard.scenes.first.actions.last.params['latex'],
        contains(r'\frac{12}{3}'),
      );
      expect(bridge.lastImageBytes, isNotNull);
      expect(bridge.lastPrompt, contains('3x + 4 = 16'));
      expect(bridge.calls.first, startsWith('loadModel:'));
      expect(bridge.calls[1], 'generateStoryboard');
      expect(bridge.calls.last, 'unloadModel');
      expect(stages, contains(AiSolveStage.validating));
    });

    test('still calls unloadModel() inside finally even when inference fails', () async {
      final bridge = _FakeMediaPipeBridge(shouldThrowOnGenerate: true);
      final provider = MediaPipeGemmaProvider(
        bridge: bridge,
        modelPath: '/data/local/tmp/gemma-3n-e2b-it.task',
        modelName: 'Gemma 3n E2B',
        validateFileExists: false,
      );

      await expectLater(
        () => provider.solve(const AiSolveRequest(problemText: 'x + 1 = 2')),
        throwsA(isA<StateError>()),
      );
      expect(bridge.calls.last, 'unloadModel');
    });
  });

  group('ModelManagerStore RAM & storage guardrails', () {
    test('evaluates RAM compatibility accurately across E2B and E4B', () {
      final e2b = OfflineModelCatalog.all[0];
      final e4b = OfflineModelCatalog.all[1];

      final lowRamStore = ModelManagerStore.inMemory(
        hardwareInfo: const DeviceHardwareInfo(
          totalRamMb: 4096,
          availRamMb: 1800,
          freeStorageMb: 2048,
          lowMemory: true,
        ),
      );
      expect(lowRamStore.ramAdvisoryFor(e2b), RamCompatibility.insufficient);
      expect(lowRamStore.ramAdvisoryFor(e4b), RamCompatibility.insufficient);
      expect(lowRamStore.hasEnoughStorageFor(e2b), isFalse);

      final midRamStore = ModelManagerStore.inMemory(
        hardwareInfo: const DeviceHardwareInfo(
          totalRamMb: 6144,
          availRamMb: 3200,
          freeStorageMb: 10000,
          lowMemory: false,
        ),
      );
      expect(midRamStore.ramAdvisoryFor(e2b), RamCompatibility.tight);
      expect(midRamStore.ramAdvisoryFor(e4b), RamCompatibility.insufficient);
      expect(midRamStore.hasEnoughStorageFor(e2b), isTrue);

      final highRamStore = ModelManagerStore.inMemory(
        hardwareInfo: const DeviceHardwareInfo(
          totalRamMb: 12288,
          availRamMb: 8000,
          freeStorageMb: 30000,
          lowMemory: false,
        ),
      );
      expect(highRamStore.ramAdvisoryFor(e2b), RamCompatibility.optimal);
      expect(highRamStore.ramAdvisoryFor(e4b), RamCompatibility.optimal);
    });
  });

  group('AiSolverService offline routing', () {
    test('routes to MediaPipeGemmaProvider when offlineGemma3n is active and installed', () {
      final aiConfig = AiConfigStore.inMemory(
        initialProvider: AiProviderType.offlineGemma3n,
      );
      final mgr = ModelManagerStore.inMemory(
        installedModelId: 'gemma-3n-e2b-it',
      );
      final repo = SolutionRepository.inMemory();
      final bridge = _FakeMediaPipeBridge();

      final service = AiSolverService(
        configStore: aiConfig,
        repository: repo,
        modelManager: mgr,
        mediaPipeBridge: bridge,
      );

      final provider = service.resolveActiveProvider();
      expect(provider, isA<MediaPipeGemmaProvider>());
      expect(provider.type, AiProviderType.offlineGemma3n);
    });
  });
}
