import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';

/// A continuously flickering flame drawn with a [CustomPainter].
///
/// [active] flames glow in the brand orange/red; inactive ones render as a
/// cold grey ember so a broken streak reads instantly.
class FlameWidget extends StatefulWidget {
  const FlameWidget({
    super.key,
    this.size = 64,
    this.active = true,
    this.intensity = 1,
  });

  final double size;
  final bool active;

  /// 0..1 — taller, brighter flame the closer to 1 (drive it from streak length).
  final double intensity;

  @override
  State<FlameWidget> createState() => _FlameWidgetState();
}

class _FlameWidgetState extends State<FlameWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: Size(widget.size, widget.size * 1.18),
            painter: _FlamePainter(
              t: _controller.value,
              active: widget.active,
              intensity: widget.intensity.clamp(0.0, 1.0),
            ),
          );
        },
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  _FlamePainter({
    required this.t,
    required this.active,
    required this.intensity,
  });

  final double t;
  final bool active;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final phase = t * 2 * math.pi;
    // Two out-of-phase sine waves give an organic flicker.
    final flicker = 0.5 + 0.5 * math.sin(phase);
    final flicker2 = 0.5 + 0.5 * math.sin(phase * 1.7 + 1.1);

    final scaleY = 0.92 + 0.08 * flicker + 0.12 * intensity;
    final sway = (flicker2 - 0.5) * w * 0.10;

    final outer = active
        ? AppTheme.atomicOrange
        : const Color(0xFF4B4B52);
    final mid = active ? const Color(0xFFFF5A1F) : const Color(0xFF3A3A40);
    final inner = active ? const Color(0xFFFFE08A) : const Color(0xFF5A5A62);

    _drawTeardrop(canvas, w, h, 0.78 * scaleY, sway, outer, 0.95);
    _drawTeardrop(canvas, w, h, 0.55 * scaleY, sway * 1.3, mid, 1.0);
    _drawTeardrop(canvas, w, h, 0.32 * scaleY, sway * 1.5, inner, 1.0);

    if (active) {
      final glow = Paint()
        ..color = AppTheme.atomicOrange.withOpacity(0.18 + 0.12 * flicker)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
      canvas.drawCircle(Offset(w / 2, h * 0.62), w * 0.42, glow);
    }
  }

  void _drawTeardrop(
    Canvas canvas,
    double w,
    double h,
    double scale,
    double sway,
    Color color,
    double opacity,
  ) {
    final cx = w / 2 + sway;
    final baseY = h * 0.96;
    final tipY = h * (0.96 - 0.86 * scale);
    final halfWidth = w * 0.30 * scale;

    final path = Path()
      ..moveTo(cx, tipY)
      // right side curving down to a rounded base
      ..cubicTo(
        cx + halfWidth * 0.7,
        tipY + (baseY - tipY) * 0.35,
        cx + halfWidth,
        baseY - (baseY - tipY) * 0.30,
        cx,
        baseY,
      )
      // left side back up to the tip
      ..cubicTo(
        cx - halfWidth,
        baseY - (baseY - tipY) * 0.30,
        cx - halfWidth * 0.7,
        tipY + (baseY - tipY) * 0.35,
        cx,
        tipY,
      )
      ..close();

    final paint = Paint()
      ..color = color.withOpacity(opacity)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FlamePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.active != active ||
      oldDelegate.intensity != intensity;
}
