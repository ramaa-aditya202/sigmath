import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sigmath/core/ai/ai_config_store.dart';
import 'package:sigmath/core/ai/ai_provider.dart';
import 'package:sigmath/core/ai/providers/gemini_byok_provider.dart';
import 'package:sigmath/core/ai/providers/openai_compatible_provider.dart';

void main() {
  const validStoryboardJson = r'''
  {
    "version": 1,
    "title": "Integral Sederhana",
    "topic": "calculus",
    "language": "id",
    "layout": "split_visual_equation",
    "scenes": [
      {
        "id": "s1",
        "title": "Aturan Pangkat",
        "narration_spoken": "Integral dari x kuadrat adalah sepertiga x pangkat tiga.",
        "display_caption": "∫ x² dx = 1/3 x³ + C",
        "actions": [
          { "type": "show_equation", "latex": "\int x^2 dx = \frac{1}{3}x^3 + C" }
        ]
      }
    ]
  }
  ''';

  group('AiConfigStore.inMemory', () {
    test('stores, masks, and clears API keys cleanly', () async {
      final store = AiConfigStore.inMemory();
      expect(store.hasGeminiKey, isFalse);
      expect(store.hasActiveCloudKey, isFalse);

      await store.saveGeminiConfig(
        apiKey: 'AIzaSyDemoKey1234567890ABCD',
        model: 'gemini-2.5-pro',
      );
      expect(store.hasGeminiKey, isTrue);
      expect(store.hasActiveCloudKey, isTrue);
      expect(store.geminiModel, 'gemini-2.5-pro');
      expect(AiConfigStore.maskedKey(store.geminiApiKey), 'AIza••••ABCD');

      await store.clearGeminiKey();
      expect(store.hasGeminiKey, isFalse);
      expect(store.hasActiveCloudKey, isFalse);
    });
  });

  group('GeminiByokProvider', () {
    test('sends multimodal request with inlineData and parses + repairs LaTeX JSON', () async {
      late Uri capturedUri;
      late Map<String, dynamic> capturedBody;

      final client = MockClient((req) async {
        capturedUri = req.url;
        capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': validStoryboardJson},
                  ],
                },
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final provider = GeminiByokProvider(
        apiKey: 'AIzaTestKey',
        model: 'gemini-2.5-flash',
        client: client,
      );

      final stages = <AiSolveStage>[];
      final res = await provider.solve(
        AiSolveRequest(
          problemText: 'Hitung integral x^2',
          imageBytes: Uint8List.fromList([137, 80, 78, 71]),
          imageMimeType: 'image/png',
          language: 'id',
        ),
        onStage: stages.add,
      );

      expect(capturedUri.toString(), contains('gemini-2.5-flash:generateContent'));
      expect(capturedUri.queryParameters['key'], 'AIzaTestKey');
      final parts =
          ((capturedBody['contents'] as List).first as Map)['parts'] as List;
      expect(parts.length, 2);
      expect((parts[1] as Map)['inlineData']['mimeType'], 'image/png');
      expect(res.storyboard.title, 'Integral Sederhana');
      expect(
        res.storyboard.scenes.first.actions.first.params['latex'],
        contains(r'\frac{1}{3}'),
      );
      expect(stages, contains(AiSolveStage.preparingImage));
      expect(stages, contains(AiSolveStage.validating));
    });

    test('maps 403 and 429 HTTP errors accurately', () async {
      final authClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'message': 'API key not valid'},
          }),
          403,
        ),
      );
      final p1 = GeminiByokProvider(apiKey: 'bad', client: authClient);
      await expectLater(
        () => p1.testConnection(),
        throwsA(
          isA<AiProviderException>().having((e) => e.isAuthError, 'isAuthError', isTrue),
        ),
      );

      final rateClient = MockClient(
        (_) async => http.Response('{"error":{"message":"Quota exceeded"}}', 429),
      );
      final p2 = GeminiByokProvider(apiKey: 'ok', client: rateClient);
      await expectLater(
        () => p2.solve(const AiSolveRequest(problemText: '2x=4')),
        throwsA(
          isA<AiProviderException>().having((e) => e.isRateLimit, 'isRateLimit', isTrue),
        ),
      );
    });
  });

  group('OpenAiCompatibleProvider', () {
    test('retries without response_format if endpoint returns 400 rejecting it', () async {
      var callCount = 0;
      final client = MockClient((req) async {
        callCount++;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        expect(req.headers['Authorization'], 'Bearer sk-demo');
        if (callCount == 1) {
          expect(body.containsKey('response_format'), isTrue);
          return http.Response(
            '{"error":{"message":"response_format is not supported"}}',
            400,
          );
        }
        expect(body.containsKey('response_format'), isFalse);
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': validStoryboardJson},
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final provider = OpenAiCompatibleProvider(
        apiKey: 'sk-demo',
        baseUrl: 'https://example.com/v1/',
        model: 'gpt-4o-mini',
        client: client,
      );

      final res = await provider.solve(
        AiSolveRequest(
          problemText: 'Integral x^2',
          imageBytes: Uint8List.fromList([1, 2, 3]),
          language: 'id',
        ),
      );

      expect(callCount, 2);
      expect(res.storyboard.scenes.length, 1);
    });

    test('testConnection checks /models endpoint', () async {
      final okClient = MockClient((req) async {
        expect(req.url.path, endsWith('/models'));
        return http.Response('{"data":[]}', 200);
      });
      final provider = OpenAiCompatibleProvider(
        apiKey: 'sk-test',
        client: okClient,
      );
      await provider.testConnection();
    });
  });
}
