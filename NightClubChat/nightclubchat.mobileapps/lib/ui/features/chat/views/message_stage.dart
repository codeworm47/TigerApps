import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/message.dart';
import '../../../core/fit_text.dart';
import '../../../core/theme.dart';

class MessageStage extends StatefulWidget {
  const MessageStage({super.key, required this.message, required this.height});

  final Message message;
  final double height;

  @override
  State<MessageStage> createState() => _MessageStageState();
}

class _MessageStageState extends State<MessageStage>
    with SingleTickerProviderStateMixin {
  static const _padding = EdgeInsets.symmetric(horizontal: 24, vertical: 20);

  late final _entrance = AnimationController(vsync: this, duration: Motion.pop);
  late final _scale = Tween(
    begin: 0.82,
    end: 1.0,
  ).chain(CurveTween(curve: Motion.spring)).animate(_entrance);
  late final _opacity = CurvedAnimation(
    parent: _entrance,
    curve: const Interval(0, 0.4, curve: Motion.easeOut),
  );
  bool _started = false;
  double _fontSize = double.infinity;
  Timer? _regrow;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void didUpdateWidget(MessageStage old) {
    super.didUpdateWidget(old);
    if (widget.height == old.height) return;
    _regrow?.cancel();
    _regrow = Timer(
      Motion.quick,
      () => setState(() => _fontSize = double.infinity),
    );
  }

  @override
  void dispose() {
    _regrow?.cancel();
    _opacity.dispose();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final light = SpeakerLight.of(widget.message.side);
    final style = TextStyle(
      fontFamily: 'Fredoka',
      fontWeight: FontWeight.w700,
      height: 1.12,
      letterSpacing: -0.5,
      color: Palette.cream,
      shadows: [
        Shadow(color: light.key, blurRadius: 14),
        Shadow(color: light.key.withValues(alpha: 0.7), blurRadius: 42),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = fitFontSize(
          text: widget.message.text,
          style: style,
          box: Size(
            constraints.maxWidth - _padding.horizontal,
            widget.height - _padding.vertical,
          ),
        );
        _fontSize = math.min(_fontSize, fitted);

        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _BurstPainter(
                    _entrance,
                    seed: widget.message.id.hashCode,
                    light: light,
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.height),
              child: Center(
                child: Padding(
                  padding: _padding,
                  child: FadeTransition(
                    opacity: _opacity,
                    child: ScaleTransition(
                      scale: _scale,
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          widget.message.text,
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: style.copyWith(fontSize: _fontSize),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress, {required this.seed, required this.light})
    : super(repaint: progress);

  final Animation<double> progress;
  final int seed;
  final SpeakerLight light;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;

    final random = math.Random(seed);
    final travel = Motion.easeOut.transform(t);
    final fade = 1 - Curves.easeInOut.transform(t);
    final center = size.center(Offset.zero);
    final colors = [light.key, light.fill, Palette.gold, Palette.roseGold];

    for (var i = 0; i < 26; i++) {
      final angle = i / 26 * 2 * math.pi + random.nextDouble() * 0.5;
      final distance =
          size.shortestSide * (0.28 + random.nextDouble() * 0.42) * travel;
      final radius = 6 + random.nextDouble() * 9;
      final spin = (random.nextDouble() - 0.5) * 1.4;
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade);

      canvas.save();
      canvas.translate(
        center.dx + math.cos(angle) * distance,
        center.dy + math.sin(angle) * distance,
      );
      canvas.rotate(spin * travel);
      canvas.drawPath(i.isEven ? _heart(radius) : _sparkle(radius), paint);
      canvas.restore();
    }
  }

  static Path _heart(double r) => Path()
    ..moveTo(0, r * 0.9)
    ..cubicTo(-r * 1.5, -r * 0.1, -r * 0.8, -r * 1.2, 0, -r * 0.4)
    ..cubicTo(r * 0.8, -r * 1.2, r * 1.5, -r * 0.1, 0, r * 0.9)
    ..close();

  static Path _sparkle(double r) => Path()
    ..moveTo(0, -r)
    ..quadraticBezierTo(r * 0.12, -r * 0.12, r, 0)
    ..quadraticBezierTo(r * 0.12, r * 0.12, 0, r)
    ..quadraticBezierTo(-r * 0.12, r * 0.12, -r, 0)
    ..quadraticBezierTo(-r * 0.12, -r * 0.12, 0, -r)
    ..close();

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.seed != seed || old.light != light;
}
