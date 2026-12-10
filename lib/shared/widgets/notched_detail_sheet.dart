import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import 'primary_glow_button.dart';

class DetailFieldRow {
  const DetailFieldRow({required this.label, required this.value});

  final String label;
  final String value;
}

/// Ticket/receipt-style detail sheet with side semi-circular notches and dashed divider
/// adapted directly from Trackizer's "Subscription info" Figma frame.
class NotchedDetailSheet extends StatelessWidget {
  const NotchedDetailSheet({
    super.key,
    required this.headerTitle,
    required this.heroIcon,
    required this.heroColor,
    required this.title,
    required this.subtitle,
    required this.rows,
    required this.actionLabel,
    required this.onAction,
    this.usePrimaryGlow = false,
    this.extraActions,
  });

  final String headerTitle;
  final IconData heroIcon;
  final Color heroColor;
  final String title;
  final String subtitle;
  final List<DetailFieldRow> rows;
  final String actionLabel;
  final VoidCallback onAction;
  final bool usePrimaryGlow;
  final List<Widget>? extraActions;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 40, 16, 20),
      decoration: BoxDecoration(
        color: TrackizerColors.surfaceCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: TrackizerColors.white.withValues(alpha: 0.08),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
          // Top bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: TrackizerColors.grey30,
                  ),
                ),
                Expanded(
                  child: Text(
                    headerTitle,
                    textAlign: TextAlign.center,
                    style: TrackizerTypography.bodyMedium.copyWith(
                      color: TrackizerColors.grey30,
                    ),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
          ),
          // Hero icon & title
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: heroColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: heroColor.withValues(alpha: 0.4)),
            ),
            child: Icon(heroIcon, color: heroColor, size: 34),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TrackizerTypography.h4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TrackizerTypography.bodyMedium.copyWith(
              color: TrackizerColors.grey40,
            ),
          ),
          const SizedBox(height: 18),
          // Ticket dashed divider with side semi-circular notches
          SizedBox(
            height: 24,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: CustomPaint(
                    size: const Size(double.infinity, 2),
                    painter: _DashedLinePainter(),
                  ),
                ),
                Positioned(
                  left: -12,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: TrackizerColors.gray100,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Positioned(
                  right: -12,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: const BoxDecoration(
                      color: TrackizerColors.gray100,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Metadata rows box
          Container(
            margin: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: TrackizerColors.grey80,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: TrackizerColors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Column(
              children: rows
                  .map(
                    (r) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Text(
                            r.label,
                            style: TrackizerTypography.h2.copyWith(
                              color: TrackizerColors.white,
                            ),
                          ),
                          const Spacer(),
                          Flexible(
                            child: Text(
                              r.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TrackizerTypography.bodyMedium.copyWith(
                                color: TrackizerColors.grey30,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (usePrimaryGlow)
                  PrimaryGlowButton(
                    label: actionLabel,
                    onPressed: onAction,
                  )
                else
                  SecondaryDarkButton(
                    label: actionLabel,
                    onPressed: onAction,
                  ),
                ...?extraActions,
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = TrackizerColors.grey60
      ..strokeWidth = 1.5;
    const dashWidth = 6.0;
    const dashSpace = 5.0;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset((x + dashWidth).clamp(0, size.width), size.height / 2),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
