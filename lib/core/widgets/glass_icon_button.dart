import 'package:flutter_svg/svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

/// Round glass button with an SVG icon or text label.
/// Pass [isActive] to make it a toggle.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    this.iconPath,
    this.label,
    this.tooltip,
    required this.onTap,
    this.activeIconPath,
    this.isActive,
    this.switchColors,
    this.size = 40,
    this.iconSize = 24,
    this.showBackground = true,
    this.iconColor,
  }) : assert(
         iconPath != null || label != null,
         'Either iconPath or label must be provided.',
       );

  final String? iconPath;
  final String? label;

  /// Shown while active. Falls back to [iconPath].
  final String? activeIconPath;

  /// `null` for a plain button, true/false for a toggle.
  final bool? isActive;

  final bool? switchColors;

  /// Also used as the screen reader label.
  final String? tooltip;

  /// `null` disables the button.
  final VoidCallback? onTap;

  final double size;
  final double iconSize;

  /// false = no glass fill; press scale, icon/label animation, semantics and
  /// tooltip still work. (The lens flex needs the lens, so it is skipped too.)
  final bool showBackground;

  /// Overrides the default content color (white, or primary when active).
  /// Still dimmed when [onTap] is null.
  final Color? iconColor;

  static const Duration _switchDuration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final active = switchColors == true
        ? !(isActive ?? false)
        : (isActive ?? false);
    final resolvedIconPath = iconPath != null
        ? (active ? (activeIconPath ?? iconPath) : iconPath)
        : null;
    final useIcon = resolvedIconPath != null;

    final tint = active
        ? cs.secondaryContainer
        : cs.primary.withValues(alpha: .12);
    final baseColor =
        iconColor ??
        (switchColors == true
            ? cs.onPrimaryContainer
            : (active ? cs.primary : Colors.white));
    final contentColor = onTap == null
        ? baseColor.withValues(alpha: 0.4)
        : baseColor;

    final Widget content = useIcon
        ? SvgPicture.asset(
            resolvedIconPath,
            key: ValueKey(('icon', resolvedIconPath, active)),
            width: iconSize,
            height: iconSize,
            colorFilter: ColorFilter.mode(contentColor, BlendMode.srcIn),
          )
        : Padding(
            key: ValueKey(('label', label, active)),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              label!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(color: contentColor),
            ),
          );
    // Built once. LiquidPress carries the touch behavior with or without glass.
    final Widget press = LiquidPress(
      semanticLabel: tooltip ?? label ?? '',
      onTap: onTap,
      pressedScale: 1.25,
      child: Center(
        child: AnimatedSwitcher(
          duration: _switchDuration,
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: animation,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: content,
        ),
      ),
    );

    final Widget body = showBackground
        ? TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: tint),
            duration: _switchDuration,
            child: press,
            builder: (context, color, child) => LiquidGlassLens(
              style: themedGlassStyle(
                theme,
                shape: LiquidGlassShape.roundedRectangle(cornerRadius: size),
                accent: color,
              ),
              touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
              child: child!,
            ),
          )
        : press;

    final Widget button = Semantics(
      toggled: isActive,
      child: SizedBox.square(dimension: size, child: body),
    );
    if (tooltip == null || tooltip!.isEmpty) {
      return button;
    }

    return Tooltip(
      message: tooltip!,
      excludeFromSemantics: true, // LiquidPress already announces it
      child: button,
    );
  }
}
