import 'dart:typed_data';

import '../storyboard/storyboard_models.dart';
import 'ai_config_store.dart';

enum AiSolveStage {
  preparingImage,
  analyzingProblem,
  solvingMath,
  buildingStoryboard,
  validating,
}

class AiSolveRequest {
  const AiSolveRequest({
    this.problemText,
    this.imageBytes,
    this.imageMimeType = 'image/png',
    this.language = 'id',
  });

  final String? problemText;
  final Uint8List? imageBytes;
  final String imageMimeType;
  final String language;

  bool get hasImage => imageBytes != null && imageBytes!.isNotEmpty;
  bool get hasText => problemText != null && problemText!.trim().isNotEmpty;
}

class AiSolveResult {
  const AiSolveResult({
    required this.storyboard,
    required this.rawResponse,
    required this.problemSummary,
    this.warnings = const [],
  });

  final SigmathStoryboard storyboard;
  final String rawResponse;
  final String problemSummary;
  final List<String> warnings;
}

class AiProviderException implements Exception {
  const AiProviderException(
    this.message, {
    this.statusCode,
    this.isAuthError = false,
    this.isRateLimit = false,
  });

  final String message;
  final int? statusCode;
  final bool isAuthError;
  final bool isRateLimit;

  @override
  String toString() => 'AiProviderException($statusCode): $message';
}

abstract class AiProvider {
  AiProviderType get type;
  String get displayName;
  bool get supportsVision;

  Future<AiSolveResult> solve(
    AiSolveRequest request, {
    void Function(AiSolveStage stage)? onStage,
    bool Function()? isCancelled,
  });

  Future<void> testConnection();
}
