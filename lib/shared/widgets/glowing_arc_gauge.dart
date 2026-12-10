import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';

/// Trackizer 240Â° open-bottom glowing Coral arc gauge with subtle dotted radial rings.
class GlowingArcGauge extends StatelessWidget {
  const GlowingArcGauge({
    super.key,
    required this.progress,
    required this.centerContent,
    this.size = 260,
    this.strokeWidth = 10,
    this.accentColor = TrackizerColors.accentCoral,
  });

  final double progress;
  final Widget centerContent;
  final double size;
  final double strokeWidth;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _GlowingArcPainter(
              progress: progress.clamp(0.0, 1.0),
              strokeWidth: strokeWidth,
              accentColor: accentColor,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: centerContent,
          ),
        ],
      ),
    );
  }
}

class _GlowingArcPainter extends CustomPainter {
  _GlowingArcPainter({
    required this.progress,
    required this.strokeWidth,
    required this.accentColor,
  });

  final double progress;
  final double strokeWidth;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.54);
    final radius = (size.width / 2) - 26;
    const startAngle = (140 * math.pi) / 180;
    const sweepTotal = (260 * math.pi) / 180;

    // Subtle dotted radial rings behind the arc (matching Figma Home screen)
    final dotPaint = Paint()
      ..color = TrackizerColors.grey50.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    for (final ringOffset in [14.0, -18.0]) {
      final r = radius + ringOffset;
      const dotCount = 54;
      for (var i = 0; i <= dotCount; i++) {
        final angle = startAngle + (sweepTotal * (i / dotCount));
        final dx = center.dx + r * math.cos(angle);
        final dy = center.dy + r * math.sin(angle);
        canvas.drawCircle(Offset(dx, dy), 1.1, dotPaint);
      }
    }

    final rect = Rect.fromCircle(center: center, radius: radius);

    // Background track
    final trackPaint = Paint()
      ..color = TrackizerColors.grey70.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    if (progress <= 0) return;

    final sweepActive = sweepTotal * progress;

    // Outer glow
    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 8
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawArc(rect, startAngle, sweepActive, false, glowPaint);

    // Core gradient stroke
    final activePaint = Paint()
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + sweepTotal,
        colors: [
          accentColor,
          TrackizerColors.accentCoral50,
          accentColor,
        ],
        transform: const GradientRotation(math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, sweepActive, false, activePaint);
  }

  @override
  bool shouldRepaint(covariant _GlowingArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.accentColor != accentColor;
  }
}
