import 'package:flutter_svg/svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';

/// Content-sized glass pill used by the widget-grid edit button and the
/// section-header action. Both callers share this one implementation so their
/// look is identical and cannot drift.
///
/// A flexing [LiquidGlassLens] takes its rest size from `constraints.biggest`.
/// Inside a `Row` the width constraint is unbounded, which silently disables
/// the flex; `IntrinsicWidth` cannot help because the lens contains a
/// `LayoutBuilder`. Measuring the label with [TextPainter] instead gives the
/// lens a finite, tight width while still adapting to the label's text.
class GlassPillButton extends StatelessWidget {
  const GlassPillButton({
    super.key,
    required this.label,
    required this.iconPath,
    required this.onTap,
    this.height = 32,
    this.iconSize = 12,
    this.labelStyle,
  });

  final String label;
  final String iconPath;
  final VoidCallback onTap;
  final double height;
  final double iconSize;
  final TextStyle? labelStyle;

  static const double sidePadding = 16;
  static const double gap = 8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = labelStyle ?? theme.textTheme.labelMedium;
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      maxLines: 1,
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      // Without the MediaQuery scaler the measurement matches a 1.0x font,
      // but on a device with larger text the real Text is much wider and
      // overflows the pill. TextPainter defaults to no scaling.
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    // +1 covers sub-pixel rounding so the text never clips at the rim.
    final width = (painter.width + 2 * sidePadding + gap + iconSize).ceil() + 1;

    return SizedBox(
      width: width.toDouble(),
      height: height,
      child: LiquidGlassLens(
        style: themedGlassStyle(
          theme,
          shape: const LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 32,
          ),
          accent: theme.colorScheme.secondaryContainer,
          blur: scrollGlassBlur,
        ),
        touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(32),
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(width: sidePadding),
                Text(
                  label,
                  style: style?.copyWith(
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(width: gap),
                SvgPicture.asset(
                  iconPath,
                  width: iconSize,
                  height: iconSize,
                  colorFilter: ColorFilter.mode(
                    theme.colorScheme.onSecondaryContainer,
                    BlendMode.srcIn,
                  ),
                ),
                const SizedBox(width: sidePadding),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
