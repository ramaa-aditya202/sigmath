import 'package:material_ui/material_ui.dart';

import '../../core/theme/trackizer_colors.dart';

/// Trackizer floating capsule bottom navigation bar with concave center notch & glowing Coral + FAB.
class FloatingPillNavBar extends StatelessWidget {
  const FloatingPillNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onCenterAddPressed,
    required this.labels,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCenterAddPressed;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: SizedBox(
          height: 76,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // Notched pill bar
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SizedBox(
                  height: 60,
                  child: CustomPaint(
                    painter: _NotchedPillPainter(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          _NavItem(
                            icon: Icons.home_rounded,
                            label: labels[0],
                            selected: currentIndex == 0,
                            onTap: () => onTabSelected(0),
                          ),
                          _NavItem(
                            icon: Icons.grid_view_rounded,
                            label: labels[1],
                            selected: currentIndex == 1,
                            onTap: () => onTabSelected(1),
                          ),
                          const SizedBox(width: 68),
                          _NavItem(
                            icon: Icons.video_library_rounded,
                            label: labels[2],
                            selected: currentIndex == 2,
                            onTap: () => onTabSelected(2),
                          ),
                          _NavItem(
                            icon: Icons.tune_rounded,
                            label: labels[3],
                            selected: currentIndex == 3,
                            onTap: () => onTabSelected(3),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Elevated glowing center + button
              Positioned(
                top: 0,
                child: GestureDetector(
                  onTap: onCenterAddPressed,
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: TrackizerColors.coralCtaGradient,
                      boxShadow: [
                        BoxShadow(
                          color: TrackizerColors.accentCoral.withValues(
                            alpha: 0.55,
                          ),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: TrackizerColors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? TrackizerColors.white : TrackizerColors.grey40;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Tooltip(
          message: label,
          child: SizedBox(
            height: 56,
            child: Center(
              child: Icon(
                icon,
                size: 23,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotchedPillPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    const cornerR = 18.0;
    const notchRadius = 33.0;

    final path = Path()
      ..moveTo(cornerR, 0)
      ..lineTo(cx - notchRadius - 8, 0)
      ..cubicTo(
        cx - notchRadius + 2,
        0,
        cx - notchRadius + 4,
        24,
        cx,
        25,
      )
      ..cubicTo(
        cx + notchRadius - 4,
        24,
        cx + notchRadius - 2,
        0,
        cx + notchRadius + 8,
        0,
      )
      ..lineTo(w - cornerR, 0)
      ..quadraticBezierTo(w, 0, w, cornerR)
      ..lineTo(w, h - cornerR)
      ..quadraticBezierTo(w, h, w - cornerR, h)
      ..lineTo(cornerR, h)
      ..quadraticBezierTo(0, h, 0, h - cornerR)
      ..lineTo(0, cornerR)
      ..quadraticBezierTo(0, 0, cornerR, 0)
      ..close();

    final fill = Paint()
      ..color = TrackizerColors.navPillBg.withValues(alpha: 0.94)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fill);

    final border = Paint()
      ..color = TrackizerColors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, border);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
