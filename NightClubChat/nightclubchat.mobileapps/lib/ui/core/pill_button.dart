import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum PillStyle { glass, primary, outlined, danger }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = PillStyle.glass,
    this.icon,
    this.fontSize = 19,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillStyle style;
  final IconData? icon;
  final double fontSize;

  static const _radius = BorderRadius.all(Radius.circular(30));
  static const _innerRadius = BorderRadius.all(Radius.circular(28.5));

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    return Pressable(
      onPressed: onPressed,
      borderRadius: _radius,
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: _radius, gradient: _border),
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: _innerRadius,
              gradient: _fill,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 57),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20, color: _iconColor),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        textWidthBasis: TextWidthBasis.longestLine,
                        style: TextStyle(
                          fontSize: fontSize,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: Palette.cream,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Color get _iconColor =>
      style == PillStyle.glass ? Palette.gold : Palette.cream;

  Gradient get _border => switch (style) {
    PillStyle.glass => const LinearGradient(
      colors: [Palette.roseGold, Palette.hotPink, Palette.violet],
    ),
    PillStyle.primary => const LinearGradient(
      colors: [Palette.roseGold, Palette.hotPink],
    ),
    PillStyle.outlined => const LinearGradient(
      colors: [Palette.muted, Palette.muted],
    ),
    PillStyle.danger => const LinearGradient(
      colors: [Palette.red, Palette.red],
    ),
  };

  Gradient get _fill => switch (style) {
    PillStyle.glass => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0, 0.48, 0.52, 1],
      colors: [
        Color(0xFF6B2459),
        Color(0xFF4C1741),
        Color(0xFF3F1136),
        Color(0xFF4A1541),
      ],
    ),
    PillStyle.primary => const LinearGradient(
      colors: [Color(0xFFDB1773), Palette.magenta],
    ),
    PillStyle.outlined => const LinearGradient(
      colors: [Palette.plum, Palette.plum],
    ),
    PillStyle.danger => const LinearGradient(
      colors: [Palette.red, Palette.red],
    ),
  };
}

class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onPressed,
    this.borderRadius,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final BorderRadius? borderRadius;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: widget.semanticLabel,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: Motion.press,
          curve: Motion.easeOut,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: widget.borderRadius,
              onHighlightChanged: (down) => setState(() => _down = down),
              onFocusChange: (focused) => setState(() => _focused = focused),
              onTap: onPressed == null
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      onPressed();
                    },
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: widget.borderRadius,
                  border: _focused && _keyboardDriven
                      ? Border.all(color: Palette.gold, width: 3)
                      : null,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool get _keyboardDriven =>
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
}
