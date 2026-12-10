import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../storyboard/storyboard_parser.dart';
import '../ai_config_store.dart';
import '../ai_provider.dart';
import '../storyboard_prompt_builder.dart';

class OpenAiCompatibleProvider implements AiProvider {
  OpenAiCompatibleProvider({
    required this.apiKey,
    this.baseUrl = AiConfigStore.defaultOpenAiBaseUrl,
    this.model = AiConfigStore.defaultOpenAiModel,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final String baseUrl;
  final String model;
  final http.Client _client;

  String get _cleanBaseUrl => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  @override
  AiProviderType get type => AiProviderType.openAiCompatible;

  @override
  String get displayName => 'OpenAI ($model)';

  @override
  bool get supportsVision => true;

  @override
  Future<void> testConnection() async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiProviderException(
        'API key OpenAI-compatible belum diisi.',
        isAuthError: true,
      );
    }

    final uri = Uri.parse('$_cleanBaseUrl/models');
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: {'Authorization': 'Bearer $key'})
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const AiProviderException('Koneksi ke endpoint timeout.');
    } catch (e) {
      throw AiProviderException('Gagal menghubungi endpoint: $e');
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return;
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
        'API key OpenAI-compatible belum diatur.',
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

    final userPrompt = StoryboardPromptBuilder.buildUserPrompt(request);
    final dynamic userContent;
    if (request.hasImage) {
      final b64 = base64Encode(request.imageBytes!);
      userContent = [
        {'type': 'text', 'text': userPrompt},
        {
          'type': 'image_url',
          'image_url': {
            'url': 'data:${request.imageMimeType};base64,$b64',
          },
        },
      ];
    } else {
      userContent = userPrompt;
    }

    final messages = [
      {
        'role': 'system',
        'content': StoryboardPromptBuilder.buildSystemPrompt(
          language: request.language,
        ),
      },
      {
        'role': 'user',
        'content': userContent,
      },
    ];

    onStage?.call(AiSolveStage.analyzingProblem);
    checkCancelled();

    final uri = Uri.parse('$_cleanBaseUrl/chat/completions');
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $key',
    };

    onStage?.call(AiSolveStage.solvingMath);
    var res = await _postChat(
      uri: uri,
      headers: headers,
      messages: messages,
      includeResponseFormat: true,
    );

    // Some OpenAI-compatible servers reject response_format: json_object -> retry cleanly without it
    if (res.statusCode == 400 &&
        res.body.toLowerCase().contains('response_format')) {
      checkCancelled();
      res = await _postChat(
        uri: uri,
        headers: headers,
        messages: messages,
        includeResponseFormat: false,
      );
    }

    checkCancelled();
    if (res.statusCode < 200 || res.statusCode >= 300) {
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

  Future<http.Response> _postChat({
    required Uri uri,
    required Map<String, String> headers,
    required List<Map<String, dynamic>> messages,
    required bool includeResponseFormat,
  }) async {
    final payload = <String, dynamic>{
      'model': model,
      'temperature': 0.2,
      'messages': messages,
      if (includeResponseFormat) 'response_format': {'type': 'json_object'},
    };
    try {
      return await _client
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 65));
    } on TimeoutException {
      throw const AiProviderException(
        'Permintaan ke API timeout. Coba periksa koneksi atau ganti model.',
      );
    } catch (e) {
      throw AiProviderException('Gagal menghubungi endpoint AI: $e');
    }
  }

  String _extractResponseText(String responseBody) {
    final decoded = jsonDecode(responseBody);
    if (decoded is! Map) {
      throw const AiProviderException('Respons AI tidak valid.');
    }
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw const AiProviderException('Pilihan respons AI kosong.');
    }
    final first = choices.first;
    if (first is Map && first['message'] is Map) {
      final content = (first['message'] as Map)['content'];
      if (content is String && content.trim().isNotEmpty) {
        return content.trim();
      }
      if (content is List) {
        final buf = StringBuffer();
        for (final part in content) {
          if (part is Map && part['text'] is String) {
            buf.write(part['text']);
          }
        }
        final out = buf.toString().trim();
        if (out.isNotEmpty) return out;
      }
    }
    throw const AiProviderException('Konten storyboard kosong dari AI.');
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

    return AiProviderException(
      detail,
      statusCode: res.statusCode,
      isAuthError: res.statusCode == 401 || res.statusCode == 403,
      isRateLimit: res.statusCode == 429,
    );
  }
}
