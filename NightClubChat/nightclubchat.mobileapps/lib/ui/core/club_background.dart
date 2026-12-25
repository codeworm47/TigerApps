import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

class ClubBackground extends StatefulWidget {
  const ClubBackground({
    super.key,
    required this.child,
    this.light = SpeakerLight.me,
    this.intensity = 1,
    this.particles = true,
  });

  final Widget child;
  final SpeakerLight light;
  final double intensity;
  final bool particles;

  @override
  State<ClubBackground> createState() => _ClubBackgroundState();
}

class _ClubBackgroundState extends State<ClubBackground>
    with SingleTickerProviderStateMixin {
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: widget.light.key),
            duration: Motion.pop,
            curve: Motion.easeOut,
            builder: (context, key, _) => TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: widget.light.fill),
              duration: Motion.pop,
              curve: Motion.easeOut,
              builder: (context, fill, _) => CustomPaint(
                painter: _ClubPainter(
                  drift: _drift,
                  keyLight: key!,
                  fillLight: fill!,
                  intensity: widget.intensity,
                  particles: widget.particles,
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _ClubPainter extends CustomPainter {
  _ClubPainter({
    required this.drift,
    required this.keyLight,
    required this.fillLight,
    required this.intensity,
    required this.particles,
  }) : super(repaint: drift);

  final Animation<double> drift;
  final Color keyLight;
  final Color fillLight;
  final double intensity;
  final bool particles;

  static final _motes = List.generate(22, (i) {
    final random = math.Random(i * 7919);
    return (
      x: random.nextDouble(),
      y: random.nextDouble(),
      radius: 1.2 + random.nextDouble() * 2.6,
      laps: 1 + random.nextInt(2),
      sway: random.nextDouble() * math.pi * 2,
      warm: random.nextInt(3) == 0,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Palette.night);
    final t = drift.value * 2 * math.pi;
    final reach = size.longestSide;

    _glow(
      canvas,
      Offset(
        size.width * (0.18 + 0.14 * math.sin(t)),
        size.height * (0.2 + 0.05 * math.cos(t)),
      ),
      reach * 0.55,
      keyLight,
      0.5,
    );
    _glow(
      canvas,
      Offset(
        size.width * (0.95 + 0.1 * math.cos(t)),
        size.height * (0.46 + 0.07 * math.sin(t)),
      ),
      reach * 0.42,
      fillLight,
      0.3,
    );
    _glow(
      canvas,
      Offset(size.width * (0.4 + 0.2 * math.sin(t + 2)), size.height * 1.05),
      reach * 0.42,
      Palette.magenta,
      0.36,
    );

    if (!particles) return;
    final paint = Paint();
    for (final mote in _motes) {
      final progress = (mote.y - drift.value * mote.laps) % 1.0;
      final x = mote.x * size.width + math.sin(t * 2 + mote.sway) * 14;
      final fade = math.sin(progress * math.pi);
      paint.color = (mote.warm ? Palette.gold : keyLight).withValues(
        alpha: 0.55 * fade * intensity,
      );
      canvas.drawCircle(Offset(x, progress * size.height), mote.radius, paint);
    }
  }

  void _glow(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double alpha,
  ) {
    final bounds = Rect.fromCircle(center: center, radius: radius);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: alpha * intensity),
            color.withValues(alpha: alpha * intensity * 0.35),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_ClubPainter old) =>
      old.keyLight != keyLight ||
      old.fillLight != fillLight ||
      old.intensity != intensity ||
      old.particles != particles;
}
