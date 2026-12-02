import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

/// Pill-shaped glass switch: a glass track with the usual lit rim and a plain
/// round thumb that slides along it.
///
/// Only the track is a lens. The thumb is a flat circle drawn on top: its
/// colour already comes semi-transparent from the theme, and a second lens
/// would be glass on glass for no visible gain.
///
/// Colours (all from the theme):
/// * on:  track `secondaryContainer`, thumb `onPrimaryContainer`
/// * off: track `primaryContainer`,   thumb `onSurfaceVariant`
///
/// The package's own `LiquidGlassSwitch` is deliberately not used.
///
/// The switch usually sits on a glass tile, so the track uses the gentle
/// "glass on glass" refraction from `glass_settings.dart`; a strong lens would
/// distort the tile underneath it.
class GlassSwitch extends StatelessWidget {
  const GlassSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;

  /// `null` disables the switch (dimmed, no tap).
  final ValueChanged<bool>? onChanged;

  /// Read by screen readers together with the on/off state.
  final String? semanticLabel;

  static const double width = 56;
  static const double height = 32;
  static const double thumbSize = 24;
  static const double _thumbInset = (height - thumbSize) / 2;

  static const Duration _duration = Duration(milliseconds: 260);
  static const LiquidGlassShape _shape =
      LiquidGlassShape.continuousRoundedRectangle(cornerRadius: height);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final enabled = onChanged != null;

    final trackTint = value ? cs.secondaryContainer : cs.primaryContainer;
    final thumbColor = value ? cs.onPrimaryContainer : cs.onSurfaceVariant;

    return Semantics(
      toggled: value,
      child: LiquidPress(
        semanticLabel: semanticLabel,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: SizedBox(
            width: width,
            height: height,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: trackTint),
              duration: _duration,
              builder: (context, tint, _) => LiquidGlassLens(
                style: themedGlassStyle(
                  theme,
                  shape: _shape,
                  accent: tint,
                  blur: scrollGlassBlur,
                  refractionIndex: capsuleGlassRefractionIndex,
                  refractionWidth: capsuleGlassRefractionWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(_thumbInset),
                  child: AnimatedAlign(
                    duration: _duration,
                    curve: Curves.easeOutBack,
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: _duration,
                      width: thumbSize,
                      height: thumbSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: thumbColor,
                      ),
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
