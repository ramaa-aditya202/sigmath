import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';

class ArcSegment {
  const ArcSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

/// Multi-segment glowing 180Â° arc gauge matching Trackizer's Spending & Budgets screen.
class MultiSegmentArcGauge extends StatelessWidget {
  const MultiSegmentArcGauge({
    super.key,
    required this.segments,
    required this.centerContent,
    this.width = 250,
    this.strokeWidth = 9,
  });

  final List<ArcSegment> segments;
  final Widget centerContent;
  final double width;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: width * 0.62,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          CustomPaint(
            size: Size(width, width * 0.62),
            painter: _MultiSegmentPainter(
              segments: segments,
              strokeWidth: strokeWidth,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: centerContent,
          ),
        ],
      ),
    );
  }
}

class _MultiSegmentPainter extends CustomPainter {
  _MultiSegmentPainter({
    required this.segments,
    required this.strokeWidth,
  });

  final List<ArcSegment> segments;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 12);
    final radius = (size.width / 2) - 22;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = (165 * math.pi) / 180;
    const totalSweep = (210 * math.pi) / 180;

    final trackPaint = Paint()
      ..color = TrackizerColors.grey70.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    final totalVal = segments.fold<double>(
      0,
      (sum, item) => sum + math.max(0, item.value),
    );
    if (totalVal <= 0) return;

    const gapRadians = 0.085;
    final nonZero = segments.where((s) => s.value > 0).toList();
    final usableSweep = totalSweep - (gapRadians * math.max(0, nonZero.length - 1));

    var cursor = startAngle;
    for (final seg in nonZero) {
      final segSweep = (seg.value / totalVal) * usableSweep;
      if (segSweep <= 0.01) continue;

      final glow = Paint()
        ..color = seg.color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 7
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawArc(rect, cursor, segSweep, false, glow);

      final stroke = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, cursor, segSweep, false, stroke);

      cursor += segSweep + gapRadians;
    }
  }

  @override
  bool shouldRepaint(covariant _MultiSegmentPainter oldDelegate) {
    return oldDelegate.segments != segments;
  }
}
