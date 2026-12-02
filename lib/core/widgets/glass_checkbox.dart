import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

/// Glass checkbox: a small rounded-square lens with the usual lit rim and a
/// check mark that draws itself in.
///
/// Colours (all from the theme), matching [GlassSwitch]:
/// * checked:   glass `secondaryContainer`, mark `onPrimaryContainer`
/// * unchecked: glass `primaryContainer`, no mark
///
/// Like the switch it normally sits on a glass tile, so it uses the gentle
/// "glass on glass" refraction from `glass_settings.dart`.
class GlassCheckbox extends StatelessWidget {
  const GlassCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.size = 24,
  });

  final bool value;

  /// `null` disables the checkbox (dimmed, no tap).
  final ValueChanged<bool>? onChanged;

  /// Read by screen readers together with the checked state.
  final String? semanticLabel;

  final double size;

  static const Duration _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final enabled = onChanged != null;
    final tint = value ? cs.secondaryContainer : cs.primaryContainer;

    return Semantics(
      checked: value,
      child: LiquidPress(
        semanticLabel: semanticLabel,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: SizedBox.square(
            dimension: size,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: tint),
              duration: _duration,
              builder: (context, color, _) => LiquidGlassLens(
                style: themedGlassStyle(
                  theme,
                  shape: LiquidGlassShape.continuousRoundedRectangle(
                    cornerRadius: size * 0.34,
                  ),
                  accent: color,
                  blur: scrollGlassBlur,
                  refractionIndex: capsuleGlassRefractionIndex,
                  refractionWidth: capsuleGlassRefractionWidth,
                ),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: value ? 1 : 0),
                  duration: _duration,
                  curve: Curves.easeOut,
                  builder: (context, progress, _) => CustomPaint(
                    painter: _CheckPainter(
                      progress: progress,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Strokes a check mark, revealing it from the short arm to the long arm as
/// [progress] goes 0 -> 1.
class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final w = size.width;
    final h = size.height;
    final full = Path()
      ..moveTo(w * 0.26, h * 0.52)
      ..lineTo(w * 0.43, h * 0.69)
      ..lineTo(w * 0.75, h * 0.33);

    final metric = full.computeMetrics().first;
    final visible = metric.extractPath(0, metric.length * progress);
    canvas.drawPath(
      visible,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.progress != progress || old.color != color;
}
