import 'dart:convert';

import 'storyboard_models.dart';

class StoryboardParseException implements Exception {
  const StoryboardParseException(this.message);
  final String message;

  @override
  String toString() => 'StoryboardParseException: $message';
}

class StoryboardParseResult {
  const StoryboardParseResult({
    required this.storyboard,
    this.warnings = const [],
  });

  final SigmathStoryboard storyboard;
  final List<String> warnings;
}

/// Defensive parser & LaTeX backslash auto-repairer for Declarative JSON Storyboard v1.
class StoryboardParser {
  static const List<String> _latexCommands = [
    'frac',
    'dfrac',
    'tfrac',
    'sqrt',
    'times',
    'theta',
    'tau',
    'tan',
    'text',
    'textbf',
    'triangle',
    'beta',
    'binom',
    'bar',
    'begin',
    'neq',
    'nu',
    'nabla',
    'notin',
    'right',
    'rightarrow',
    'Rightarrow',
    'rho',
    'pi',
    'pm',
    'partial',
    'phi',
    'varphi',
    'psi',
    'alpha',
    'approx',
    'angle',
    'cdot',
    'cos',
    'csc',
    'cot',
    'cup',
    'cap',
    'Delta',
    'delta',
    'div',
    'degree',
    'epsilon',
    'equiv',
    'eta',
    'exists',
    'forall',
    'gamma',
    'Gamma',
    'ge',
    'geq',
    'infty',
    'int',
    'in',
    'lambda',
    'le',
    'leq',
    'left',
    'leftarrow',
    'Leftarrow',
    'lim',
    'ln',
    'log',
    'matrix',
    'mathbb',
    'mathbf',
    'mu',
    'omega',
    'Omega',
    'overline',
    'perp',
    'parallel',
    'prod',
    'sec',
    'sigma',
    'Sigma',
    'sim',
    'sin',
    'subset',
    'sum',
    'underline',
    'vec',
    'vee',
    'wedge',
    'widehat',
    'xi',
    'zeta',
  ];

  static final RegExp _latexCmdPattern = RegExp(
    '^(?:${_latexCommands.join('|')})(?![A-Za-z])',
  );

  static StoryboardParseResult parseWithProseFallback(
    String rawInput, {
    String language = 'id',
    String? fallbackTitle,
  }) {
    try {
      return parse(rawInput);
    } on StoryboardParseException {
      final recovered = _recoverFromPlainText(
        rawInput,
        language: language,
        fallbackTitle: fallbackTitle,
      );
      if (recovered != null) return recovered;
      rethrow;
    }
  }

  static StoryboardParseResult parse(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const StoryboardParseException('Input JSON kosong.');
    }

    final extracted = _extractJsonObject(trimmed);
    if (extracted == null) {
      throw const StoryboardParseException(
        'Tidak ditemukan objek JSON storyboard yang valid.',
      );
    }

    final warnings = <String>[];
    Map<String, dynamic> decoded;
    try {
      decoded = _decodeWithRepair(extracted, warnings);
    } catch (e) {
      throw StoryboardParseException('Gagal mem-parsing JSON: $e');
    }

    final rawScenes = decoded['scenes'];
    if (rawScenes is! List || rawScenes.isEmpty) {
      throw const StoryboardParseException(
        'Storyboard harus memiliki minimal 1 adegan pada array "scenes".',
      );
    }

    final scenes = <StoryboardScene>[];
    for (var i = 0; i < rawScenes.length; i++) {
      final rawScene = rawScenes[i];
      if (rawScene is! Map) {
        warnings.add('Scene index $i diabaikan karena bukan objek.');
        continue;
      }
      final sceneMap = Map<String, dynamic>.from(rawScene);
      final id = _asNonEmptyString(sceneMap['id']) ?? 's${i + 1}';
      final title = _asNonEmptyString(sceneMap['title']) ?? 'Adegan ${i + 1}';
      final caption =
          _asNonEmptyString(sceneMap['display_caption']) ??
          _asNonEmptyString(sceneMap['caption']) ??
          title;
      final narration =
          _asNonEmptyString(sceneMap['narration_spoken']) ??
          _asNonEmptyString(sceneMap['narration']) ??
          caption;

      double? durationSec;
      final rawDur = sceneMap['duration_sec'] ?? sceneMap['duration'];
      if (rawDur is num && rawDur > 0) {
        durationSec = rawDur.toDouble();
      }

      final rawActions = sceneMap['actions'];
      final actions = <StoryboardAction>[];
      if (rawActions is List) {
        for (var j = 0; j < rawActions.length; j++) {
          final item = rawActions[j];
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final type = _asNonEmptyString(map['type']) ?? 'step_note';
          map.remove('type');

          if (!StoryboardAction.knownTypes.contains(type)) {
            warnings.add(
              'Aksi tidak dikenal "$type" pada $id diubah menjadi step_note.',
            );
            final fallbackText =
                _asNonEmptyString(map['text']) ??
                _asNonEmptyString(map['latex']) ??
                _asNonEmptyString(map['label']) ??
                caption;
            actions.add(
              StoryboardAction(
                type: 'step_note',
                params: {'text': fallbackText},
              ),
            );
          } else {
            actions.add(StoryboardAction(type: type, params: map));
          }
        }
      }

      if (actions.isEmpty) {
        actions.add(
          StoryboardAction(
            type: 'step_note',
            params: {'text': caption},
          ),
        );
      }

      scenes.add(
        StoryboardScene(
          id: id,
          title: title,
          narrationSpoken: narration,
          displayCaption: caption,
          durationSec: durationSec,
          actions: actions,
        ),
      );
    }

    if (scenes.isEmpty) {
      throw const StoryboardParseException(
        'Tidak ada adegan valid yang dapat dirender.',
      );
    }

    final version = (decoded['version'] is num)
        ? (decoded['version'] as num).toInt()
        : 1;
    final title =
        _asNonEmptyString(decoded['title']) ?? 'Penjelasan Matematika';
    final topic = MathTopic.fromString(decoded['topic']?.toString());
    final language = _asNonEmptyString(decoded['language']) ?? 'id';
    final layout = StoryboardLayout.fromString(decoded['layout']?.toString());

    return StoryboardParseResult(
      storyboard: SigmathStoryboard(
        version: version,
        title: title,
        topic: topic,
        language: language,
        layout: layout,
        scenes: scenes,
      ),
      warnings: warnings,
    );
  }

  static Map<String, dynamic> _decodeWithRepair(
    String jsonText,
    List<String> warnings,
  ) {
    // Always repair unescaped LaTeX backslashes inside JSON string literals first,
    // because jsonDecode silently turns `\frac`, `\times`, `\beta`, `\neq` into
    // form-feed/tab/backspace/newline control characters even without throwing!
    final repaired = repairLatexBackslashes(jsonText);
    if (repaired != jsonText) {
      warnings.add('Auto-repaired unescaped LaTeX backslashes in JSON.');
    }

    final dynamic parsed = jsonDecode(repaired);
    if (parsed is! Map) {
      throw const FormatException('Root JSON bukan objek.');
    }
    return Map<String, dynamic>.from(parsed);
  }

  /// Repairs single backslashes inside JSON string literals when they clearly start
  /// a LaTeX command (e.g. `\frac`, `\times`, `\theta`, `\beta`, `\neq`, `\sqrt`)
  /// or an invalid JSON escape (like `\s`, `\c`, `\l`, `\p`, `\d`), while preserving
  /// valid already-escaped `\\` and genuine `\n` newlines / `\"` quotes.
  static String repairLatexBackslashes(String input) {
    final out = StringBuffer();
    var inString = false;
    var i = 0;

    while (i < input.length) {
      final ch = input[i];
      if (!inString) {
        out.write(ch);
        if (ch == '"') inString = true;
        i++;
        continue;
      }

      if (ch == '"') {
        out.write(ch);
        inString = false;
        i++;
        continue;
      }

      if (ch == r'\') {
        if (i + 1 >= input.length) {
          out.write(r'\\');
          i++;
          continue;
        }

        final next = input[i + 1];
        // Already escaped backslash: keep pair intact
        if (next == r'\') {
          out.write(r'\\');
          i += 2;
          continue;
        }

        // Valid JSON quote or unicode escape
        if (next == '"' || next == '/' || next == 'u') {
          out.write(ch);
          out.write(next);
          i += 2;
          continue;
        }

        // Check if `\...` matches a LaTeX command (especially `\frac`, `\times`, `\beta`, `\neq`, `\right`)
        final tail = input.substring(i + 1);
        if (_latexCmdPattern.hasMatch(tail)) {
          out.write(r'\\');
          i++;
          continue;
        }

        // Standard JSON escapes `\n`, `\r`, `\t`, `\b`, `\f` when NOT a LaTeX command
        if (next == 'n' || next == 'r' || next == 't' || next == 'b' || next == 'f') {
          out.write(ch);
          out.write(next);
          i += 2;
          continue;
        }

        // Any other invalid JSON escape like `\s`, `\c`, `\p`, `\{`, `\}` -> escape backslash
        out.write(r'\\');
        i++;
        continue;
      }

      out.write(ch);
      i++;
    }

    return out.toString();
  }

  static String? _extractJsonObject(String input) {
    // Strip closed markdown fence first, or opening fence if output truncated before closing ```
    var candidate = input.trim();
    final closedFence = RegExp(
      r'```(?:json)?\s*([\s\S]*?)```',
      caseSensitive: false,
    ).firstMatch(candidate);
    if (closedFence != null) {
      candidate = closedFence.group(1)!.trim();
    } else {
      final openFence = RegExp(
        r'```(?:json)?\s*([\s\S]*)',
        caseSensitive: false,
      ).firstMatch(candidate);
      if (openFence != null) {
        candidate = openFence.group(1)!.trim();
      }
    }

    // Collect balanced `{...}` candidates so preamble sets like `{2, 3}` are skipped
    // in favor of the actual storyboard object containing `"scenes"`.
    final balancedObjects = <String>[];
    var searchFrom = 0;
    while (searchFrom < candidate.length) {
      final start = candidate.indexOf('{', searchFrom);
      if (start < 0) break;

      var depth = 0;
      var inString = false;
      var escaped = false;
      int? endIdx;
      for (var i = start; i < candidate.length; i++) {
        final c = candidate[i];
        if (escaped) {
          escaped = false;
          continue;
        }
        if (c == r'\' && inString) {
          escaped = true;
          continue;
        }
        if (c == '"') {
          inString = !inString;
          continue;
        }
        if (!inString) {
          if (c == '{') depth++;
          if (c == '}') {
            depth--;
            if (depth == 0) {
              endIdx = i;
              break;
            }
          }
        }
      }

      if (endIdx != null) {
        balancedObjects.add(candidate.substring(start, endIdx + 1));
        searchFrom = endIdx + 1;
      } else {
        // Truncated JSON starting at `start` (no matching `}`)
        final truncated = candidate.substring(start);
        if (truncated.contains('"scenes"')) {
          return _repairTruncatedJson(truncated);
        }
        break;
      }
    }

    for (final obj in balancedObjects) {
      if (obj.contains('"scenes"')) return obj;
    }
    return balancedObjects.isNotEmpty ? balancedObjects.first : null;
  }

  static String _repairTruncatedJson(String fragment) {
    final stack = <String>[];
    var inString = false;
    var escaped = false;
    var lastContainerBoundary = -1;
    final boundaryStacks = <int, List<String>>{};

    for (var i = 0; i < fragment.length; i++) {
      final c = fragment[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (c == r'\' && inString) {
        escaped = true;
        continue;
      }
      if (c == '"') {
        inString = !inString;
        continue;
      }
      if (!inString) {
        if (c == '{' || c == '[') {
          stack.add(c);
          lastContainerBoundary = i;
          boundaryStacks[i] = List<String>.from(stack);
        } else if (c == '}' || c == ']') {
          if (stack.isNotEmpty) stack.removeLast();
          lastContainerBoundary = i;
          boundaryStacks[i] = List<String>.from(stack);
        } else if (c == ',') {
          lastContainerBoundary = i - 1;
          boundaryStacks[i - 1] = List<String>.from(stack);
        }
      }
    }

    var trimmed = fragment.trimRight();
    var openStack = stack;

    if (inString) {
      // If truncated inside a value (after `:`) or array string, closing `"` makes it valid!
      final afterBoundary = lastContainerBoundary >= 0
          ? fragment.substring(lastContainerBoundary + 1)
          : fragment;
      final insideArray = openStack.isNotEmpty && openStack.last == '[';
      if (insideArray || afterBoundary.contains(':')) {
        trimmed = '$fragment"';
      } else if (lastContainerBoundary >= 0) {
        // Truncated inside an object key name: roll back to the last complete entry
        trimmed = fragment.substring(0, lastContainerBoundary + 1);
        openStack = boundaryStacks[lastContainerBoundary] ?? stack;
      }
    } else if (trimmed.endsWith(',') || trimmed.endsWith(':')) {
      if (lastContainerBoundary >= 0) {
        trimmed = fragment.substring(0, lastContainerBoundary + 1);
        openStack = boundaryStacks[lastContainerBoundary] ?? stack;
      }
    }

    trimmed = trimmed.trimRight();
    while (trimmed.endsWith(',')) {
      trimmed = trimmed.substring(0, trimmed.length - 1).trimRight();
    }

    final out = StringBuffer(trimmed);
    for (var i = openStack.length - 1; i >= 0; i--) {
      out.write(openStack[i] == '{' ? '}' : ']');
    }
    return out.toString();
  }

  static StoryboardParseResult? _recoverFromPlainText(
    String rawInput, {
    required String language,
    String? fallbackTitle,
  }) {
    final cleaned = rawInput
        .replaceAll(RegExp(r'```[\s\S]*?```'), '')
        .trim();
    if (cleaned.length < 12) return null;

    final isId = language.toLowerCase() != 'en';
    // Split into step blocks by numbered lines or double newlines
    var blocks = cleaned
        .split(RegExp(r'\n\s*(?=(?:\d+[.)]|Langkah\s+\d+|Step\s+\d+))', caseSensitive: false))
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();

    if (blocks.length <= 1) {
      blocks = cleaned
          .split(RegExp(r'\n{2,}|\n(?=[-*•]\s+)'))
          .map((b) => b.trim())
          .where((b) => b.isNotEmpty)
          .toList();
    }

    if (blocks.isEmpty) return null;
    if (blocks.length > 6) {
      blocks = blocks.take(6).toList();
    }

    final latexBlockRegex = RegExp(
      r'\$\$([\s\S]+?)\$\$|\\\[([\s\S]+?)\\\]|\$([^$\n]+?)\$|\\\((.+?)\\\)',
    );

    final scenes = <StoryboardScene>[];
    String? lastEquationLatex;

    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final actions = <StoryboardAction>[];

      for (final m in latexBlockRegex.allMatches(block)) {
        final expr = (m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? '')
            .trim();
        if (expr.isNotEmpty) {
          lastEquationLatex = expr;
          actions.add(
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'rec_${i}_${actions.length}',
                'latex': expr,
                'accent': i == 0 ? 'white' : 'coral',
              },
            ),
          );
        }
      }

      // If no explicit $...$ delimiters, look for lines with equation operators (=, <, >)
      if (actions.isEmpty) {
        for (final line in block.split('\n')) {
          final l = line.replaceAll(RegExp(r'^[\d.)\-*•\s]+'), '').trim();
          if (l.isNotEmpty &&
              l.length <= 60 &&
              RegExp(r'[=<>]').hasMatch(l) &&
              RegExp(r'[0-9xXyYaAbBcC]').hasMatch(l)) {
            lastEquationLatex = l;
            actions.add(
              StoryboardAction(
                type: 'show_equation',
                params: {
                  'id': 'rec_${i}_${actions.length}',
                  'latex': l,
                  'accent': 'coral',
                },
              ),
            );
          }
        }
      }

      final plainText = block
          .replaceAll(RegExp(r'\$\$|\$|\\\[|\\\]|\\\(|\\\)'), '')
          .replaceAll(RegExp(r'[*#`]'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final caption = plainText.length > 96
          ? '${plainText.substring(0, 93)}...'
          : plainText;

      if (plainText.isNotEmpty) {
        actions.add(
          StoryboardAction(
            type: 'step_note',
            params: {'text': plainText},
          ),
        );
      }

      final isLast = i == blocks.length - 1;
      if (isLast && lastEquationLatex != null) {
        actions.add(
          StoryboardAction(
            type: 'final_answer',
            params: {
              'latex': lastEquationLatex,
              'label': isId ? 'Hasil Akhir' : 'Final Answer',
            },
          ),
        );
      }

      scenes.add(
        StoryboardScene(
          id: 's${i + 1}',
          title: '${isId ? "Langkah" : "Step"} ${i + 1}',
          narrationSpoken: plainText.replaceAll(r'\', ' '),
          displayCaption: caption,
          actions: actions,
        ),
      );
    }

    if (scenes.isEmpty) return null;

    final title = _asNonEmptyString(fallbackTitle) ??
        (isId ? 'Penjelasan Matematika' : 'Math Explanation');

    return StoryboardParseResult(
      storyboard: SigmathStoryboard(
        version: 1,
        title: title,
        topic: MathTopic.algebra,
        language: isId ? 'id' : 'en',
        layout: StoryboardLayout.equationOnly,
        scenes: scenes,
      ),
      warnings: const ['Recovered storyboard from plain-text AI response'],
    );
  }

  static String? _asNonEmptyString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }
}
