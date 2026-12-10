import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../storyboard/storyboard_parser.dart';
import '../ai_config_store.dart';
import '../ai_provider.dart';
import '../storyboard_prompt_builder.dart';

class GeminiByokProvider implements AiProvider {
  GeminiByokProvider({
    required this.apiKey,
    this.model = AiConfigStore.defaultGeminiModel,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _client;

  static const _baseApi = 'https://generativelanguage.googleapis.com/v1beta';

  @override
  AiProviderType get type => AiProviderType.geminiByok;

  @override
  String get displayName => 'Gemini ($model)';

  @override
  bool get supportsVision => true;

  @override
  Future<void> testConnection() async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiProviderException(
        'Gemini API key belum diisi.',
        isAuthError: true,
      );
    }

    final uri = Uri.parse(
      '$_baseApi/models/${Uri.encodeComponent(model)}?key=${Uri.encodeQueryComponent(key)}',
    );

    final http.Response res;
    try {
      res = await _client.get(uri).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AiProviderException('Koneksi ke Gemini API timeout.');
    } catch (e) {
      throw AiProviderException('Gagal menghubungi Gemini API: $e');
    }

    if (res.statusCode == 200) return;
    throw _mapHttpError(res);
  }

  @override
  Future<AiSolveResult> solve(
    AiSolveRequest request, {
    void Function(AiSolveStage stage)? onStage,
    bool Function()? isCancelled,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiProviderException(
        'Gemini API key belum diatur.',
        isAuthError: true,
      );
    }
    if (!request.hasImage && !request.hasText) {
      throw const AiProviderException(
        'Soal matematika (gambar atau teks) tidak boleh kosong.',
      );
    }

    void checkCancelled() {
      if (isCancelled != null && isCancelled()) {
        throw const AiProviderException('Proses dibatalkan oleh pengguna.');
      }
    }

    if (request.hasImage) {
      onStage?.call(AiSolveStage.preparingImage);
      checkCancelled();
    }

    final parts = <Map<String, dynamic>>[
      {'text': StoryboardPromptBuilder.buildUserPrompt(request)},
    ];

    if (request.hasImage) {
      parts.add({
        'inlineData': {
          'mimeType': request.imageMimeType,
          'data': base64Encode(request.imageBytes!),
        },
      });
    }

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {
            'text': StoryboardPromptBuilder.buildSystemPrompt(
              language: request.language,
            ),
          },
        ],
      },
      'contents': [
        {'role': 'user', 'parts': parts},
      ],
      'generationConfig': {
        'temperature': 0.2,
        'responseMimeType': 'application/json',
      },
    });

    onStage?.call(AiSolveStage.analyzingProblem);
    checkCancelled();

    final uri = Uri.parse(
      '$_baseApi/models/${Uri.encodeComponent(model)}:generateContent?key=${Uri.encodeQueryComponent(key)}',
    );

    final http.Response res;
    try {
      onStage?.call(AiSolveStage.solvingMath);
      res = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 65));
    } on TimeoutException {
      throw const AiProviderException(
        'Gemini API membutuhkan waktu terlalu lama (timeout). Coba ulangi.',
      );
    } catch (e) {
      throw AiProviderException('Gagal menghubungi Gemini API: $e');
    }

    checkCancelled();
    if (res.statusCode != 200) {
      throw _mapHttpError(res);
    }

    onStage?.call(AiSolveStage.buildingStoryboard);
    final rawText = _extractResponseText(
      utf8.decode(res.bodyBytes, allowMalformed: true),
    );

    onStage?.call(AiSolveStage.validating);
    checkCancelled();

    final parsed = StoryboardParser.parse(rawText);
    return AiSolveResult(
      storyboard: parsed.storyboard,
      rawResponse: rawText,
      problemSummary: request.hasText
          ? request.problemText!.trim()
          : parsed.storyboard.title,
      warnings: parsed.warnings,
    );
  }

  String _extractResponseText(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is! Map) {
      throw const AiProviderException('Respons Gemini tidak valid.');
    }
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiProviderException(
        'Gemini tidak menghasilkan jawaban (cek kejelasan gambar/teks soal).',
      );
    }
    final first = candidates.first;
    if (first is Map) {
      final content = first['content'];
      if (content is Map && content['parts'] is List) {
        final buffer = StringBuffer();
        for (final part in content['parts'] as List) {
          if (part is Map && part['text'] is String) {
            buffer.write(part['text']);
          }
        }
        final out = buffer.toString().trim();
        if (out.isNotEmpty) return out;
      }
    }
    throw const AiProviderException('Teks storyboard kosong dari Gemini.');
  }

  AiProviderException _mapHttpError(http.Response res) {
    var detail = 'HTTP ${res.statusCode}';
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] is Map) {
        final msg = (decoded['error'] as Map)['message']?.toString();
        if (msg != null && msg.isNotEmpty) detail = msg;
      }
    } catch (_) {}

    final isAuth =
        res.statusCode == 401 ||
        res.statusCode == 403 ||
        (res.statusCode == 400 && detail.toLowerCase().contains('api key'));
    final isRate = res.statusCode == 429;
    return AiProviderException(
      detail,
      statusCode: res.statusCode,
      isAuthError: isAuth,
      isRateLimit: isRate,
    );
  }
}
