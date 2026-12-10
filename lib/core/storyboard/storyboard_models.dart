import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../theme/trackizer_colors.dart';

enum MathTopic {
  algebra,
  functions,
  geometry2d,
  trigonometry,
  calculus,
  inequalities;

  static MathTopic fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return switch (normalized) {
      'algebra' || 'aljabar' => MathTopic.algebra,
      'functions' || 'function' || 'fungsi' || 'graph' => MathTopic.functions,
      'geometry' || 'geometry2d' || 'geometri' => MathTopic.geometry2d,
      'trigonometry' || 'trig' || 'trigonometri' => MathTopic.trigonometry,
      'calculus' || 'kalkulus' => MathTopic.calculus,
      'inequalities' || 'inequality' || 'pertidaksamaan' =>
        MathTopic.inequalities,
      _ => MathTopic.algebra,
    };
  }

  Color get accentColor => switch (this) {
    MathTopic.algebra => TrackizerColors.accentCoral,
    MathTopic.functions => TrackizerColors.accentCyan,
    MathTopic.geometry2d => TrackizerColors.primaryPurpleUi,
    MathTopic.trigonometry => TrackizerColors.accentCoral50,
    MathTopic.calculus => TrackizerColors.accentCyan50,
    MathTopic.inequalities => TrackizerColors.primaryPurple20,
  };

  IconData get iconData => switch (this) {
    MathTopic.algebra => Icons.functions_rounded,
    MathTopic.functions => Icons.show_chart_rounded,
    MathTopic.geometry2d => Icons.change_history_rounded,
    MathTopic.trigonometry => Icons.waves_rounded,
    MathTopic.calculus => Icons.area_chart_rounded,
    MathTopic.inequalities => Icons.linear_scale_rounded,
  };
}

enum StoryboardLayout {
  splitVisualEquation('split_visual_equation'),
  equationOnly('equation_only'),
  visualFocus('visual_focus');

  const StoryboardLayout(this.wireValue);
  final String wireValue;

  static StoryboardLayout fromString(String? raw) {
    return StoryboardLayout.values.firstWhere(
      (e) => e.wireValue == raw,
      orElse: () => StoryboardLayout.splitVisualEquation,
    );
  }
}

class StoryboardAction {
  const StoryboardAction({
    required this.type,
    required this.params,
  });

  final String type;
  final Map<String, dynamic> params;

  static const Set<String> knownTypes = {
    'show_equation',
    'transform_equation',
    'highlight_term',
    'step_note',
    'final_answer',
    'draw_axes',
    'plot_function',
    'plot_point',
    'shade_area',
    'annotate_tangent',
    'number_line',
    'draw_polygon',
    'draw_circle',
    'draw_segment',
    'mark_angle',
    'label_side',
    'clear_visual',
  };

  Map<String, dynamic> toJson() => {
    'type': type,
    ...params,
  };
}

class StoryboardScene {
  const StoryboardScene({
    required this.id,
    required this.title,
    required this.narrationSpoken,
    required this.displayCaption,
    required this.actions,
    this.durationSec,
  });

  final String id;
  final String title;
  final String narrationSpoken;
  final String displayCaption;
  final double? durationSec;
  final List<StoryboardAction> actions;

  double get estimatedDurationSec {
    if (durationSec != null && durationSec! > 0.5) return durationSec!;
    final words = narrationSpoken
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return (words / 2.5).clamp(3.2, 18.0);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'narration_spoken': narrationSpoken,
    'display_caption': displayCaption,
    if (durationSec != null) 'duration_sec': durationSec,
    'actions': actions.map((a) => a.toJson()).toList(),
  };
}

class SigmathStoryboard {
  const SigmathStoryboard({
    this.version = 1,
    required this.title,
    required this.topic,
    required this.language,
    this.layout = StoryboardLayout.splitVisualEquation,
    required this.scenes,
  });

  final int version;
  final String title;
  final MathTopic topic;
  final String language;
  final StoryboardLayout layout;
  final List<StoryboardScene> scenes;

  double get totalEstimatedDurationSec =>
      scenes.fold<double>(0, (sum, s) => sum + s.estimatedDurationSec);

  Map<String, dynamic> toJson() => {
    'version': version,
    'title': title,
    'topic': topic.name,
    'language': language,
    'layout': layout.wireValue,
    'scenes': scenes.map((s) => s.toJson()).toList(),
  };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}
