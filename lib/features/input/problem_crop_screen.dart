import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/settings/app_settings_controller.dart';
import '../../core/theme/trackizer_colors.dart';
import '../../core/theme/trackizer_typography.dart';
import '../../shared/widgets/primary_glow_button.dart';

enum _DragHandle { none, body, topLeft, topRight, bottomLeft, bottomRight }

/// Pure-Flutter Trackizer-styled image cropper with 90° rotation and max-1280px PNG export.
class ProblemCropScreen extends StatefulWidget {
  const ProblemCropScreen({
    super.key,
    required this.imageBytes,
    required this.settings,
  });

  final Uint8List imageBytes;
  final AppSettingsController settings;

  @override
  State<ProblemCropScreen> createState() => _ProblemCropScreenState();
}

class _ProblemCropScreenState extends State<ProblemCropScreen> {
  ui.Image? _decodedImage;
  int _quarterTurns = 0;
  // Normalized crop rect [0..1] in rotated display space
  Rect _cropNorm = const Rect.fromLTRB(0.08, 0.16, 0.92, 0.84);
  _DragHandle _activeHandle = _DragHandle.none;
  Rect _imageDisplayRect = Rect.zero;
  bool _isCropping = false;

  @override
  void initState() {
    super.initState();
    _decodeSource();
  }

  @override
  void dispose() {
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _decodeSource() async {
    final codec = await ui.instantiateImageCodec(widget.imageBytes);
    final frame = await codec.getNextFrame();
    if (!mounted) {
      frame.image.dispose();
      return;
    }
    setState(() => _decodedImage = frame.image);
  }

  Size get _rotatedSourceSize {
    final img = _decodedImage;
    if (img == null) return const Size(1, 1);
    final w = img.width.toDouble();
    final h = img.height.toDouble();
    return _quarterTurns.isOdd ? Size(h, w) : Size(w, h);
  }

  void _rotate90() {
    setState(() {
      _quarterTurns = (_quarterTurns + 1) % 4;
      _cropNorm = const Rect.fromLTRB(0.08, 0.16, 0.92, 0.84);
    });
  }

  void _resetCrop() {
    setState(() {
      _quarterTurns = 0;
      _cropNorm = const Rect.fromLTRB(0.08, 0.16, 0.92, 0.84);
    });
  }

  _DragHandle _hitTestHandle(Offset localPos, Rect cropPx) {
    const hitRadius = 28.0;
    if ((localPos - cropPx.topLeft).distance <= hitRadius) {
      return _DragHandle.topLeft;
    }
    if ((localPos - cropPx.topRight).distance <= hitRadius) {
      return _DragHandle.topRight;
    }
    if ((localPos - cropPx.bottomLeft).distance <= hitRadius) {
      return _DragHandle.bottomLeft;
    }
    if ((localPos - cropPx.bottomRight).distance <= hitRadius) {
      return _DragHandle.bottomRight;
    }
    if (cropPx.contains(localPos)) {
      return _DragHandle.body;
    }
    return _DragHandle.none;
  }

  void _onPanStart(DragStartDetails details) {
    if (_imageDisplayRect.isEmpty) return;
    final cropPx = Rect.fromLTRB(
      _imageDisplayRect.left + _cropNorm.left * _imageDisplayRect.width,
      _imageDisplayRect.top + _cropNorm.top * _imageDisplayRect.height,
      _imageDisplayRect.left + _cropNorm.right * _imageDisplayRect.width,
      _imageDisplayRect.top + _cropNorm.bottom * _imageDisplayRect.height,
    );
    _activeHandle = _hitTestHandle(details.localPosition, cropPx);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeHandle == _DragHandle.none || _imageDisplayRect.isEmpty) return;
    final dx = details.delta.dx / _imageDisplayRect.width;
    final dy = details.delta.dy / _imageDisplayRect.height;
    const minSpan = 0.12;

    var l = _cropNorm.left;
    var t = _cropNorm.top;
    var r = _cropNorm.right;
    var b = _cropNorm.bottom;

    switch (_activeHandle) {
      case _DragHandle.body:
        final w = r - l;
        final h = b - t;
        l = (l + dx).clamp(0.0, 1.0 - w);
        t = (t + dy).clamp(0.0, 1.0 - h);
        r = l + w;
        b = t + h;
        break;
      case _DragHandle.topLeft:
        l = (l + dx).clamp(0.0, r - minSpan);
        t = (t + dy).clamp(0.0, b - minSpan);
        break;
      case _DragHandle.topRight:
        r = (r + dx).clamp(l + minSpan, 1.0);
        t = (t + dy).clamp(0.0, b - minSpan);
        break;
      case _DragHandle.bottomLeft:
        l = (l + dx).clamp(0.0, r - minSpan);
        b = (b + dy).clamp(t + minSpan, 1.0);
        break;
      case _DragHandle.bottomRight:
        r = (r + dx).clamp(l + minSpan, 1.0);
        b = (b + dy).clamp(t + minSpan, 1.0);
        break;
      case _DragHandle.none:
        break;
    }

    setState(() {
      _cropNorm = Rect.fromLTRB(l, t, r, b);
    });
  }

  Future<void> _confirmCrop() async {
    final img = _decodedImage;
    if (img == null || _isCropping) return;
    setState(() => _isCropping = true);

    try {
      final rotSize = _rotatedSourceSize;
      // First render rotated full image into an offscreen canvas if rotated, or direct crop
      final cropW = (_cropNorm.width * rotSize.width).round().clamp(16, 4096);
      final cropH = (_cropNorm.height * rotSize.height).round().clamp(16, 4096);

      const maxDim = 1280.0;
      final scale = math.min(
        1.0,
        maxDim / math.max(cropW.toDouble(), cropH.toDouble()),
      );
      final outW = math.max(16, (cropW * scale).round());
      final outH = math.max(16, (cropH * scale).round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // Translate so the cropped origin maps to (0,0), scale, then rotate around origin
      canvas.scale(scale, scale);
      canvas.translate(
        -_cropNorm.left * rotSize.width,
        -_cropNorm.top * rotSize.height,
      );

      switch (_quarterTurns) {
        case 1:
          canvas.translate(rotSize.width, 0);
          canvas.rotate(math.pi / 2);
          break;
        case 2:
          canvas.translate(rotSize.width, rotSize.height);
          canvas.rotate(math.pi);
          break;
        case 3:
          canvas.translate(0, rotSize.height);
          canvas.rotate(-math.pi / 2);
          break;
        default:
          break;
      }

      canvas.drawImage(img, Offset.zero, Paint()..filterQuality = FilterQuality.high);
      final picture = recorder.endRecording();
      final croppedImg = await picture.toImage(outW, outH);
      final byteData = await croppedImg.toByteData(
        format: ui.ImageByteFormat.png,
      );
      croppedImg.dispose();
      picture.dispose();

      if (!mounted) return;
      if (byteData != null) {
        Navigator.of(context).pop(byteData.buffer.asUint8List());
      }
    } finally {
      if (mounted) setState(() => _isCropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.settings.locale);

    return Scaffold(
      backgroundColor: TrackizerColors.gray100,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Text(
                      s.cropScreenTitle,
                      textAlign: TextAlign.center,
                      style: TrackizerTypography.h3,
                    ),
                  ),
                  IconButton(
                    onPressed: _rotate90,
                    tooltip: 'Rotate 90°',
                    icon: const Icon(Icons.rotate_right_rounded),
                  ),
                  IconButton(
                    onPressed: _resetCrop,
                    tooltip: 'Reset',
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Text(
                s.cropHint,
                textAlign: TextAlign.center,
                style: TrackizerTypography.bodySmall,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _decodedImage == null
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: TrackizerColors.accentCoral,
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final fitted = applyBoxFit(
                            BoxFit.contain,
                            _rotatedSourceSize,
                            constraints.biggest,
                          );
                          final w = fitted.destination.width;
                          final h = fitted.destination.height;
                          final left = (constraints.maxWidth - w) / 2;
                          final top = (constraints.maxHeight - h) / 2;
                          _imageDisplayRect = Rect.fromLTWH(left, top, w, h);

                          final cropPx = Rect.fromLTRB(
                            left + _cropNorm.left * w,
                            top + _cropNorm.top * h,
                            left + _cropNorm.right * w,
                            top + _cropNorm.bottom * h,
                          );

                          return GestureDetector(
                            onPanStart: _onPanStart,
                            onPanUpdate: _onPanUpdate,
                            onPanEnd: (_) => _activeHandle = _DragHandle.none,
                            child: Stack(
                              children: [
                                Positioned.fromRect(
                                  rect: _imageDisplayRect,
                                  child: RotatedBox(
                                    quarterTurns: _quarterTurns,
                                    child: RawImage(
                                      image: _decodedImage,
                                      fit: BoxFit.fill,
                                    ),
                                  ),
                                ),
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _CropOverlayPainter(
                                      cropRect: cropPx,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: PrimaryGlowButton(
                label: _isCropping ? '...' : s.cropConfirm,
                icon: Icons.auto_awesome_rounded,
                onPressed: _decodedImage == null || _isCropping
                    ? null
                    : _confirmCrop,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  _CropOverlayPainter({required this.cropRect});

  final Rect cropRect;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final dimPath = Path()
      ..addRect(full)
      ..addRect(cropRect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      dimPath,
      Paint()..color = TrackizerColors.gray100.withValues(alpha: 0.72),
    );

    // Rule of thirds subtle lines
    final gridPaint = Paint()
      ..color = TrackizerColors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 2; i++) {
      final vx = cropRect.left + cropRect.width * (i / 3);
      final hy = cropRect.top + cropRect.height * (i / 3);
      canvas.drawLine(
        Offset(vx, cropRect.top),
        Offset(vx, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, hy),
        Offset(cropRect.right, hy),
        gridPaint,
      );
    }

    // Border
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = TrackizerColors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 4 glowing Coral corner handles
    final cornerPaint = Paint()
      ..color = TrackizerColors.accentCoral
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    const arm = 20.0;
    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.left, cropRect.top + arm)
        ..lineTo(cropRect.left, cropRect.top)
        ..lineTo(cropRect.left + arm, cropRect.top),
      cornerPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.right - arm, cropRect.top)
        ..lineTo(cropRect.right, cropRect.top)
        ..lineTo(cropRect.right, cropRect.top + arm),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.left, cropRect.bottom - arm)
        ..lineTo(cropRect.left, cropRect.bottom)
        ..lineTo(cropRect.left + arm, cropRect.bottom),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(cropRect.right - arm, cropRect.bottom)
        ..lineTo(cropRect.right, cropRect.bottom)
        ..lineTo(cropRect.right, cropRect.bottom - arm),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.cropRect != cropRect;
  }
}
