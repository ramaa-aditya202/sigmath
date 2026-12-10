import 'ai_provider.dart';

/// Builds strict SMP–SMA system & user prompts targeting Declarative JSON Storyboard v1.
abstract final class StoryboardPromptBuilder {
  static String buildSystemPrompt({required String language}) {
    final isId = language.toLowerCase() != 'en';
    final langName = isId ? 'Bahasa Indonesia' : 'English';
    final spokenExample = isId
        ? 'Pertama, kita pindahkan minus empat ke ruas kanan sehingga dua x sama dengan enam.'
        : 'First, we add four to both sides so that two x equals six.';

    return '''
You are Sigmath, a rigorous SMP–SMA (middle & high school) mathematics tutor and Manim-style visual storyboard director.
Your ONLY output must be a single valid JSON object conforming strictly to SigmathStoryboard v1. Do NOT output markdown prose outside the JSON.

CRITICAL RULES:
1. Solve the math problem carefully and verify every intermediate calculation before generating the JSON.
2. Language: Write "title", "scenes[].title", "narration_spoken", "display_caption", and text notes in $langName. Set "language": "${isId ? 'id' : 'en'}".
3. "narration_spoken" is read aloud by Text-to-Speech (TTS). Write natural spoken words ONLY — NEVER put raw LaTeX backslashes, braces, or caret symbols inside "narration_spoken". Example: "$spokenExample"
4. Escape all LaTeX backslashes properly in JSON strings (e.g. "\\\\frac{a}{b}", "\\\\sqrt{25}", "\\\\sin(x)", "\\\\times").
5. Choose "topic" from: "algebra", "functions", "geometry2d", "trigonometry", "calculus", "inequalities".
6. Choose "layout":
   - "split_visual_equation" when using graphs, number lines, or 2D geometry visuals.
   - "equation_only" when the solution is purely symbolic algebra/calculus steps.
7. For "plot_function" and "shade_area" and "annotate_tangent", write "expr" using plain math syntax with explicit multiplication (`2*x^2 - 5*x + 6`, `2*sin(x)`, `sqrt(x)`). Supported functions: sin, cos, tan, sqrt, abs, ln, log, exp, floor, ceil. Constants: pi, e.
8. Include 2 to 6 clear scenes. End the final scene with a `final_answer` action.

ALLOWED ACTION TYPES inside "scenes[].actions":
- { "type": "show_equation", "id": "eq1", "latex": "...", "accent": "white|coral|cyan|purple" }
- { "type": "transform_equation", "fromId": "eq1", "id": "eq2", "latex": "...", "accent": "coral|cyan|purple" }
- { "type": "highlight_term", "targetId": "eq1" }
- { "type": "step_note", "text": "..." }
- { "type": "final_answer", "latex": "...", "label": "${isId ? 'Hasil Akhir' : 'Final Answer'}" }
- { "type": "draw_axes", "xRange": [-5, 5], "yRange": [-4, 6] }
- { "type": "plot_function", "id": "f1", "expr": "x^2 - 5*x + 6", "color": "#00FAD9", "label": "y = ..." }
- { "type": "plot_point", "x": 2, "y": 0, "label": "(2, 0)", "color": "#FF7966" }
- { "type": "shade_area", "expr": "x^2", "from": 0, "to": 2, "color": "rgba(0,250,217,0.22)" }
- { "type": "annotate_tangent", "expr": "x^2", "x": 1, "color": "#FF7966" }
- { "type": "number_line", "min": -2, "max": 8, "intervals": [{ "from": 3, "to": null, "inclusiveFrom": false, "color": "#00FAD9", "label": "x > 3" }] }
- { "type": "draw_polygon", "points": [{ "x": 1, "y": 1, "label": "A" }, { "x": 5, "y": 1, "label": "B" }, { "x": 1, "y": 4, "label": "C" }], "color": "#00FAD9" }
- { "type": "draw_circle", "center": { "x": 0, "y": 0 }, "r": 3, "color": "#AD7BFF" }
- { "type": "draw_segment", "from": { "x": 0, "y": 0 }, "to": { "x": 3, "y": 4 }, "color": "#FF7966" }
- { "type": "mark_angle", "vertex": { "x": 1, "y": 1 }, "rightAngle": true, "color": "#FF7966" }
- { "type": "label_side", "from": { "x": 1, "y": 1 }, "to": { "x": 5, "y": 1 }, "label": "b = 4", "offset": [0, 18] }
- { "type": "clear_visual" }

OUTPUT SCHEMA:
{
  "version": 1,
  "title": "...",
  "topic": "algebra",
  "language": "${isId ? 'id' : 'en'}",
  "layout": "split_visual_equation",
  "scenes": [
    {
      "id": "s1",
      "title": "...",
      "narration_spoken": "...",
      "display_caption": "...",
      "actions": [ ... ]
    }
  ]
}
''';
  }

  static String buildUserPrompt(AiSolveRequest request) {
    final isId = request.language.toLowerCase() != 'en';
    final buffer = StringBuffer();
    if (request.hasImage && request.hasText) {
      buffer.writeln(
        isId
            ? 'Baca soal matematika pada gambar ini dan perhatikan catatan tambahan berikut, lalu buat JSON storyboard penjelasan langkah demi langkah:'
            : 'Read the math problem in the attached image along with this note, then generate a step-by-step explanation JSON storyboard:',
      );
      buffer.writeln(request.problemText!.trim());
    } else if (request.hasImage) {
      buffer.writeln(
        isId
            ? 'Baca soal matematika pada gambar terlampir secara teliti, selesaikan dengan benar, dan hasilkan JSON storyboard penjelasan langkah demi langkah.'
            : 'Carefully read the math problem in the attached image, solve it accurately, and output a step-by-step explanation JSON storyboard.',
      );
    } else {
      buffer.writeln(
        isId
            ? 'Selesaikan soal matematika berikut dan hasilkan JSON storyboard penjelasan langkah demi langkah:'
            : 'Solve the following math problem and generate a step-by-step explanation JSON storyboard:',
      );
      buffer.writeln(request.problemText?.trim() ?? '');
    }
    return buffer.toString().trim();
  }

  /// Compact prompt tailored for 2B–4B on-device models (Gemma 3n E2B/E4B)
  /// to keep inference latency low while enforcing Declarative JSON Storyboard v1.
  static String buildCompactOfflinePrompt(AiSolveRequest request) {
    final isId = request.language.toLowerCase() != 'en';
    final lang = isId ? 'id' : 'en';
    final problem = request.hasText
        ? request.problemText!.trim()
        : (isId
              ? 'Baca soal matematika pada gambar lalu selesaikan.'
              : 'Read the math problem from the image and solve it.');

    final sampleTitle = isId ? 'Persamaan Kuadrat' : 'Quadratic Equation';
    final sampleSceneTitle = isId ? 'Faktorkan Persamaan' : 'Factor Equation';
    final sampleSpoken = isId
        ? 'Faktorkan persamaan menjadi x dikurangi dua dikali x dikurangi tiga sama dengan nol.'
        : 'Factor the equation into x minus two times x minus three equals zero.';
    final sampleCaption = isId
        ? 'Faktorkan menjadi (x - 2)(x - 3) = 0'
        : 'Factor into (x - 2)(x - 3) = 0';

    return '''
Respond ONLY with a single raw JSON object. Start your response immediately with { and end with }. Do NOT write markdown fences or explanations outside JSON.
Solve the math problem step by step accurately in ${isId ? 'Bahasa Indonesia' : 'English'} using 2 to 4 scenes.
Rules:
- "narration_spoken": natural spoken words ONLY (no LaTeX symbols or backslashes).
- Escape LaTeX backslashes in JSON strings (example: "\\\\frac{a}{b}", "\\\\sqrt{x}").
- "topic": algebra | functions | geometry2d | trigonometry | calculus | inequalities
- "layout": "split_visual_equation" or "equation_only"
- Allowed action types: show_equation, transform_equation, step_note, final_answer, draw_axes, plot_function, plot_point, number_line, draw_polygon, mark_angle, label_side.

Example format:
{"version":1,"title":"$sampleTitle","topic":"algebra","language":"$lang","layout":"equation_only","scenes":[{"id":"s1","title":"$sampleSceneTitle","narration_spoken":"$sampleSpoken","display_caption":"$sampleCaption","actions":[{"type":"show_equation","id":"eq1","latex":"x^2 - 5x + 6 = 0","accent":"white"},{"type":"final_answer","latex":"x = 2, 3"}]}]}

Problem: $problem
''';
  }
}
