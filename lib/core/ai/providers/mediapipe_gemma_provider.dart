import 'dart:io';

import '../../storyboard/storyboard_parser.dart';
import '../ai_config_store.dart';
import '../ai_provider.dart';
import '../offline/mediapipe_llm_channel.dart';
import '../storyboard_prompt_builder.dart';

/// On-device Gemma 3n VLM provider via MediaPipe GenAI Platform Channel.
/// Strictly unloads model weights from RAM inside `finally` before WebView rendering.
class MediaPipeGemmaProvider implements AiProvider {
  MediaPipeGemmaProvider({
    required this.bridge,
    required this.modelPath,
    required this.modelName,
    this.preferGpu = true,
    this.validateFileExists = true,
  });

  final MediaPipeLlmBridge bridge;
  final String modelPath;
  final String modelName;
  final bool preferGpu;
  final bool validateFileExists;

  @override
  AiProviderType get type => AiProviderType.offlineGemma3n;

  @override
  String get displayName => '$modelName (Offline)';

  @override
  bool get supportsVision => true;

  @override
  Future<void> testConnection() async {
    if (modelPath.trim().isEmpty) {
      throw const AiProviderException(
        'Model offline Gemma 3n belum terpasang.',
        isAuthError: true,
      );
    }
    if (validateFileExists && !await File(modelPath).exists()) {
      throw AiProviderException('File model tidak ditemukan di $modelPath');
    }
  }

  @override
  Future<AiSolveResult> solve(
    AiSolveRequest request, {
    void Function(AiSolveStage stage)? onStage,
    bool Function()? isCancelled,
  }) async {
    await testConnection();

    void checkCancelled() {
      if (isCancelled != null && isCancelled()) {
        throw const AiProviderException('Proses dibatalkan oleh pengguna.');
      }
    }

    if (request.hasImage) {
      onStage?.call(AiSolveStage.preparingImage);
      checkCancelled();
    }

    try {
      onStage?.call(AiSolveStage.analyzingProblem);
      await bridge.loadModel(
        modelPath: modelPath,
        maxTokens: 3072,
        enableVision: request.hasImage,
        useGpu: preferGpu,
      );

      checkCancelled();
      onStage?.call(AiSolveStage.solvingMath);

      final prompt = StoryboardPromptBuilder.buildCompactOfflinePrompt(request);
      final rawText = await bridge.generateStoryboard(
        prompt: prompt,
        imageBytes: request.imageBytes,
        temperature: 0.2,
        topK: 40,
      );

      checkCancelled();
      onStage?.call(AiSolveStage.buildingStoryboard);

      if (rawText.trim().isEmpty) {
        throw const AiProviderException(
          'Model offline tidak menghasilkan keluaran storyboard.',
        );
      }

      onStage?.call(AiSolveStage.validating);
      final parsed = StoryboardParser.parseWithProseFallback(
        rawText,
        language: request.language,
        fallbackTitle: request.hasText ? request.problemText!.trim() : null,
      );

      return AiSolveResult(
        storyboard: parsed.storyboard,
        rawResponse: rawText,
        problemSummary: request.hasText
            ? request.problemText!.trim()
            : parsed.storyboard.title,
        warnings: parsed.warnings,
      );
    } finally {
      // Critical RAM guardrail: always release 2-4 GB LLM weights before WebView opens
      await bridge.unloadModel();
    }
  }
}
