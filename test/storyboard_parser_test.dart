import 'package:flutter_test/flutter_test.dart';
import 'package:sigmath/core/storyboard/sample_storyboards.dart';
import 'package:sigmath/core/storyboard/storyboard_models.dart';
import 'package:sigmath/core/storyboard/storyboard_parser.dart';

void main() {
  group('StoryboardParser', () {
    test('parses valid declarative storyboard JSON', () {
      const jsonStr = '''
      {
        "version": 1,
        "title": "Turunan Fungsi Kuadrat",
        "topic": "calculus",
        "language": "id",
        "layout": "split_visual_equation",
        "scenes": [
          {
            "id": "s1",
            "title": "Definisi",
            "narration_spoken": "Turunan dari x kuadrat adalah dua x.",
            "display_caption": "d/dx (x²) = 2x",
            "actions": [
              { "type": "show_equation", "latex": "f(x) = x^2" },
              { "type": "final_answer", "latex": "f'(x) = 2x" }
            ]
          }
        ]
      }
      ''';

      final result = StoryboardParser.parse(jsonStr);
      expect(result.storyboard.title, 'Turunan Fungsi Kuadrat');
      expect(result.storyboard.topic, MathTopic.calculus);
      expect(result.storyboard.scenes.length, 1);
      expect(result.storyboard.scenes.first.actions.length, 2);
      expect(result.warnings, isEmpty);
    });

    test('extracts JSON from markdown code fences with preamble prose', () {
      const raw = '''
      Berikut adalah storyboard penjelasannya:
      ```json
      {
        "title": "Persamaan Linear",
        "topic": "algebra",
        "scenes": [
          {
            "id": "s1",
            "title": "Langkah 1",
            "narration_spoken": "Dua x sama dengan sepuluh.",
            "display_caption": "2x = 10",
            "actions": [
              { "type": "show_equation", "latex": "2x = 10" }
            ]
          }
        ]
      }
      ```
      Semoga membantu!
      ''';

      final result = StoryboardParser.parse(raw);
      expect(result.storyboard.title, 'Persamaan Linear');
      expect(result.storyboard.topic, MathTopic.algebra);
      expect(result.storyboard.scenes.first.actions.first.type, 'show_equation');
    });

    test('auto-repairs single backslashes for LaTeX commands inside JSON strings', () {
      const brokenLatexJson = r'''
      {
        "title": "Rumus ABC & Trigonometri",
        "topic": "trigonometry",
        "scenes": [
          {
            "id": "s1",
            "title": "Substitusi",
            "narration_spoken": "Gunakan rumus pecahan dan akar.",
            "display_caption": "Rumus kuadrat",
            "actions": [
              {
                "type": "show_equation",
                "latex": "x = \frac{-b \pm \sqrt{b^2 - 4ac}}{2a} \neq 0 \times \theta \beta \right)"
              }
            ]
          }
        ]
      }
      ''';

      final result = StoryboardParser.parse(brokenLatexJson);
      final latex =
          result.storyboard.scenes.first.actions.first.params['latex']
              as String;
      expect(latex, contains(r'\frac'));
      expect(latex, contains(r'\pm'));
      expect(latex, contains(r'\sqrt'));
      expect(latex, contains(r'\neq'));
      expect(latex, contains(r'\times'));
      expect(latex, contains(r'\theta'));
      expect(latex, contains(r'\beta'));
      expect(latex, contains(r'\right)'));
      expect(result.warnings, isNotEmpty);
    });

    test('converts unknown action types into safe step_note fallbacks', () {
      const jsonWithUnknown = '''
      {
        "title": "Uji Fallback",
        "topic": "algebra",
        "scenes": [
          {
            "id": "s1",
            "title": "Aksi Aneh",
            "narration_spoken": "Catatan langkah.",
            "display_caption": "Fallback aman",
            "actions": [
              { "type": "magic_3d_hologram", "text": "Tampil sebagai catatan" }
            ]
          }
        ]
      }
      ''';

      final result = StoryboardParser.parse(jsonWithUnknown);
      final action = result.storyboard.scenes.first.actions.first;
      expect(action.type, 'step_note');
      expect(action.params['text'], 'Tampil sebagai catatan');
      expect(result.warnings, isNotEmpty);
    });

    test('throws StoryboardParseException on empty or invalid JSON', () {
      expect(
        () => StoryboardParser.parse(''),
        throwsA(isA<StoryboardParseException>()),
      );
      expect(
        () => StoryboardParser.parse('tidak ada json di sini'),
        throwsA(isA<StoryboardParseException>()),
      );
      expect(
        () => StoryboardParser.parse('{"title": "Tanpa scenes", "scenes": []}'),
        throwsA(isA<StoryboardParseException>()),
      );
    });

    test('all 4 built-in SampleStoryboards parse and round-trip cleanly', () {
      expect(SampleStoryboards.all.length, 4);
      for (final entry in SampleStoryboards.all) {
        final rawJson = entry.storyboard.toPrettyJson();
        final parsed = StoryboardParser.parse(rawJson);
        expect(parsed.storyboard.title, entry.storyboard.title);
        expect(parsed.storyboard.topic, entry.storyboard.topic);
        expect(
          parsed.storyboard.scenes.length,
          entry.storyboard.scenes.length,
        );
      }
    });

    test('skips preamble set notation like {2, 3} and picks storyboard JSON', () {
      const raw = '''
      Himpunan penyelesaiannya adalah {2, 3}. Berikut JSON-nya:
      {"version":1,"title":"Kuadrat","topic":"algebra","scenes":[{"id":"s1","title":"Akar","narration_spoken":"x sama dengan dua atau tiga.","display_caption":"x = 2, 3","actions":[{"type":"final_answer","latex":"x = 2, 3"}]}]}
      ''';

      final parsed = StoryboardParser.parse(raw);
      expect(parsed.storyboard.title, 'Kuadrat');
      expect(parsed.storyboard.scenes.length, 1);
    });

    test('repairs unclosed markdown fence and truncated JSON mid-stream', () {
      const truncated = '''
      ```json
      {
        "version": 1,
        "title": "Persamaan Terpotong",
        "topic": "algebra",
        "scenes": [
          {
            "id": "s1",
            "title": "Langkah 1",
            "narration_spoken": "Faktorkan persamaan.",
            "display_caption": "(x - 2)(x - 3) = 0",
            "actions": [
              { "type": "show_equation", "latex": "(x - 2)(x - 3) = 0" }
            ]
          },
          {
            "id": "s2",
            "title": "Langkah Terpotong
      ''';

      final parsed = StoryboardParser.parse(truncated);
      expect(parsed.storyboard.title, 'Persamaan Terpotong');
      expect(parsed.storyboard.scenes.length, greaterThanOrEqualTo(1));
    });

    test('parseWithProseFallback recovers playable storyboard from plain-text Gemma math output', () {
      const prose = '''
      1. Tuliskan persamaan kuadrat: \$x^2 - 5x + 6 = 0\$
      2. Faktorkan menjadi: \$(x - 2)(x - 3) = 0\$
      3. Jadi akar-akarnya adalah \$x = 2\$ atau \$x = 3\$.
      ''';

      final parsed = StoryboardParser.parseWithProseFallback(
        prose,
        language: 'id',
        fallbackTitle: 'x² - 5x + 6 = 0',
      );
      expect(parsed.storyboard.title, 'x² - 5x + 6 = 0');
      expect(parsed.storyboard.scenes.length, 3);
      expect(parsed.storyboard.scenes.first.actions.first.type, 'show_equation');
      expect(
        parsed.storyboard.scenes.last.actions.any((a) => a.type == 'final_answer'),
        isTrue,
      );
      expect(parsed.warnings, isNotEmpty);
    });
  });
}
