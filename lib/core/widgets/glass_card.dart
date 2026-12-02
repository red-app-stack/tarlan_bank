import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

/// The glass container used for rows and tiles in the page body: a squircle
/// lens tinted with [accent] around any [child].
///
/// By the app's convention [accent] is `secondaryContainer` for something the
/// user can open and `primaryContainer` for everything else.
///
/// Passing [onTap] makes the whole card a button that squashes and flexes
/// under the finger. Without it the card is static (children such as a
/// switch or an icon button handle their own taps).
///
/// Body glass: blur is [scrollGlassBlur], so several cards on one page can
/// share a single `LiquidGlassBatch` as long as they do not overlap.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.accent,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.cornerRadius = 16,
  });

  final Color accent;
  final Widget child;
  final VoidCallback? onTap;

  /// Read by screen readers when the card is tappable.
  final String? semanticLabel;

  final double cornerRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onTap = this.onTap;

    return LiquidGlassLens(
      style: themedGlassStyle(
        theme,
        shape: LiquidGlassShape.squircle(cornerRadius: cornerRadius),
        accent: accent,
        blur: scrollGlassBlur,
      ),
      touch: onTap == null
          ? null
          : const LiquidGlassTouch.flexing(LiquidGlassFlex()),
      child: onTap == null
          ? child
          : LiquidPress(
              semanticLabel: semanticLabel,
              onTap: onTap,
              pressedScale: 0.97,
              child: child,
            ),
    );
  }
}
