import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import 'flame_widget.dart';

/// Full-screen celebration shown when an EMOM is finished to the last round.
/// Confetti bursts, a check mark springs in, and (if there is one) the active
/// streak flame is shown to reinforce the gamification loop.
class CelebrationOverlay extends StatefulWidget {
  const CelebrationOverlay({
    super.key,
    required this.title,
    required this.rounds,
    required this.reps,
    required this.streak,
    required this.streakLabel,
    required this.roundsLabel,
    required this.repsLabel,
    required this.tapToContinue,
    required this.onDismiss,
  });

  final String title;
  final int rounds;
  final int reps;
  final int streak;
  final String streakLabel;
  final String roundsLabel;
  final String repsLabel;
  final String tapToContinue;
  final VoidCallback onDismiss;

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _confetti;
  late final List<_Confetto> _confetti2;

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..forward();
    _confetti = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..forward();
    final random = math.Random();
    _confetti2 = List.generate(90, (_) => _Confetto.random(random));
  }

  @override
  void dispose() {
    _intro.dispose();
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final checkScale = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.6, curve: Curves.elasticOut),
    );
    final contentFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

    return GestureDetector(
      onTap: widget.onDismiss,
      child: Material(
        color: Colors.black.withOpacity(0.82),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _confetti,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _ConfettiPainter(_confetti2, _confetti.value),
                  );
                },
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScaleTransition(
                          scale: checkScale,
                          child: Container(
                            width: 116,
                            height: 116,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [
                                  AppTheme.atomicOrange,
                                  Color(0xFFFF5A1F)
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.atomicOrange.withOpacity(0.5),
                                  blurRadius: 36,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.black,
                              size: 72,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FadeTransition(
                          opacity: contentFade,
                          child: Column(
                            children: [
                              Text(
                                widget.title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.2,
                                  fontStyle: FontStyle.italic,
                                  color: AppTheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CelebrationStat(
                                    value: '${widget.rounds}',
                                    label: widget.roundsLabel,
                                  ),
                                  Container(
                                    width: 1,
                                    height: 36,
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 22),
                                    color: Colors.white.withOpacity(0.15),
                                  ),
                                  _CelebrationStat(
                                    value: '${widget.reps}',
                                    label: widget.repsLabel,
                                  ),
                                ],
                              ),
                              if (widget.streak > 0) ...[
                                const SizedBox(height: 26),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 10),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.atomicOrange.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppTheme.atomicOrange
                                          .withOpacity(0.4),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      FlameWidget(
                                        size: 26,
                                        intensity: (widget.streak / 14)
                                            .clamp(0.2, 1.0),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${widget.streak} ${widget.streakLabel}',
                                        style: const TextStyle(
                                          color: AppTheme.atomicOrange,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 30),
                              Text(
                                widget.tapToContinue,
                                style: TextStyle(
                                  color: AppTheme.onSurfaceVariant
                                      .withOpacity(0.8),
                                  fontSize: 12,
                                  letterSpacing: 1,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CelebrationStat extends StatelessWidget {
  const _CelebrationStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: AppTheme.atomicOrange,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.onSurfaceVariant,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _Confetto {
  _Confetto({
    required this.x,
    required this.startY,
    required this.size,
    required this.color,
    required this.rotation,
    required this.rotationSpeed,
    required this.drift,
    required this.fallSpeed,
    required this.delay,
  });

  final double x; // 0..1 of width
  final double startY; // 0..1 of height
  final double size;
  final Color color;
  final double rotation;
  final double rotationSpeed;
  final double drift;
  final double fallSpeed;
  final double delay; // 0..0.4 of timeline

  static const List<Color> _palette = [
    AppTheme.atomicOrange,
    Color(0xFFFF5A1F),
    Color(0xFFFFE08A),
    Color(0xFF4ADE80),
    Color(0xFFFAFAFA),
    Color(0xFF60A5FA),
  ];

  factory _Confetto.random(math.Random r) {
    return _Confetto(
      x: r.nextDouble(),
      startY: -0.15 * r.nextDouble(),
      size: 6 + r.nextDouble() * 8,
      color: _palette[r.nextInt(_palette.length)],
      rotation: r.nextDouble() * math.pi * 2,
      rotationSpeed: (r.nextDouble() - 0.5) * 12,
      drift: (r.nextDouble() - 0.5) * 0.3,
      fallSpeed: 0.9 + r.nextDouble() * 0.7,
      delay: r.nextDouble() * 0.35,
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Confetto> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) {
        continue;
      }
      final y = (p.startY + local * p.fallSpeed) * size.height +
          local * 0.2 * size.height;
      if (y > size.height + 20) {
        continue;
      }
      final x = (p.x + math.sin(local * math.pi * 2) * p.drift) * size.width;
      final opacity = (1.0 - local).clamp(0.0, 1.0);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + local * p.rotationSpeed);
      final paint = Paint()..color = p.color.withOpacity(opacity);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset.zero, width: p.size, height: p.size * 0.6),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}
