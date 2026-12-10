import '../../data/solution_repository.dart';
import 'ai_config_store.dart';
import 'ai_provider.dart';
import 'offline/mediapipe_llm_channel.dart';
import 'offline/model_manager_store.dart';
import 'providers/gemini_byok_provider.dart';
import 'providers/mediapipe_gemma_provider.dart';
import 'providers/openai_compatible_provider.dart';

class AiSolverService {
  AiSolverService({
    required this.configStore,
    required this.repository,
    this.modelManager,
    MediaPipeLlmBridge? mediaPipeBridge,
  }) : _mediaPipeBridge = mediaPipeBridge ?? MethodChannelMediaPipeBridge();

  final AiConfigStore configStore;
  final SolutionRepository repository;
  final ModelManagerStore? modelManager;
  final MediaPipeLlmBridge _mediaPipeBridge;

  AiProvider resolveActiveProvider() {
    switch (configStore.activeProvider) {
      case AiProviderType.geminiByok:
        return GeminiByokProvider(
          apiKey: configStore.geminiApiKey,
          model: configStore.geminiModel,
        );
      case AiProviderType.openAiCompatible:
        return OpenAiCompatibleProvider(
          apiKey: configStore.openAiApiKey,
          baseUrl: configStore.openAiBaseUrl,
          model: configStore.openAiModel,
        );
      case AiProviderType.offlineGemma3n:
        final mgr = modelManager;
        final path = mgr?.activeInstalledModelPath;
        if (mgr != null && path != null && path.isNotEmpty) {
          final status = mgr.activeModelStatus;
          return MediaPipeGemmaProvider(
            bridge: _mediaPipeBridge,
            modelPath: path,
            modelName: status?.spec.shortName ?? 'Gemma 3n',
            preferGpu: mgr.preferGpu,
            validateFileExists: !mgr.isInitialized || !path.startsWith('/data/local/tmp/'),
          );
        }
        throw const AiProviderException(
          'Model offline Gemma 3n belum terpasang. Unduh atau impor file .task di Pengaturan → Model Offline, atau beralih ke Cloud BYOK.',
          isAuthError: true,
        );
    }
  }

  Future<SolutionRecord> solveAndSave(
    AiSolveRequest request, {
    void Function(AiSolveStage stage)? onStage,
    bool Function()? isCancelled,
  }) async {
    final provider = resolveActiveProvider();
    final result = await provider.solve(
      request,
      onStage: onStage,
      isCancelled: isCancelled,
    );
    return repository.saveStoryboard(
      storyboard: result.storyboard,
      problemText: result.problemSummary,
    );
  }
}
