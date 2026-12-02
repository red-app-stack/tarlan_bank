import 'dart:math' as math;

import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassStyle, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

/// The spring behind every liquid motion in the app. Slightly under-damped
/// (damping ratio ~0.65): it overshoots by a few percent and settles, which
/// is what reads as a fluid rather than a mechanical move.
const SpringDescription liquidSpring = SpringDescription(
  mass: 1,
  stiffness: 240,
  damping: 20,
);

/// Press feedback for controls that sit on glass: the child squashes while a
/// finger is down and springs back with a small wobble on release.
///
/// This replaces `InkWell` on glass. A Material ripple is painted on the
/// nearest `Material` ancestor, which for chrome is the Scaffold's, BEHIND the
/// lens, so the glass covers it; and on an opaque child (an avatar photo) it is
/// painted under the child. Scaling the control itself has neither problem.
class LiquidPress extends StatefulWidget {
  const LiquidPress({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.92,
    this.semanticLabel,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;

  /// `null` disables the control: no feedback, no tap.
  final VoidCallback? onTap;

  /// Scale while a finger is down.
  final double pressedScale;

  /// Read by screen readers; the control is announced as a button.
  final String? semanticLabel;

  final HitTestBehavior behavior;

  @override
  State<LiquidPress> createState() => _LiquidPressState();
}

class _LiquidPressState extends State<LiquidPress> {
  bool _down = false;

  void _setDown(bool value) {
    if (_down == value || !mounted) return;
    setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: enabled ? () => _setDown(false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.pressedScale : 1,
          // Down: quick and direct. Up: the elastic curve overshoots past 1
          // and wobbles back.
          duration: Duration(milliseconds: _down ? 80 : 460),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// A glass bar with a second glass capsule that slides behind the selected
/// item the way liquid moves: it chases the target on a spring, stretches
/// along its travel in proportion to its speed (and thins across it), then
/// settles with a small overshoot.
///
/// The capsule is glass on glass, so it is deliberately not in a batch: it
/// takes a read of its own and refracts the bar under it.
class LiquidSelectionBar extends StatefulWidget {
  const LiquidSelectionBar({
    super.key,
    required this.selected,
    required this.count,
    required this.height,
    required this.itemBuilder,
    required this.barStyle,
    required this.capsuleStyle,
    this.inset = 6,
    this.touch,
  });

  /// Index of the selected item, `0 <= selected < count`.
  final int selected;
  final int count;
  final double height;

  /// Builds one item. It is laid out in a cell of `width / count` by [height].
  final Widget Function(BuildContext context, int index) itemBuilder;

  final LiquidGlassStyle barStyle;
  final LiquidGlassStyle capsuleStyle;

  /// Gap between the capsule and the bar's edge.
  final double inset;

  /// Optional soft-body response of the whole bar to a finger.
  final LiquidGlassTouch? touch;

  @override
  State<LiquidSelectionBar> createState() => _LiquidSelectionBarState();
}

class _LiquidSelectionBarState extends State<LiquidSelectionBar>
    with SingleTickerProviderStateMixin {
  /// The capsule's position in item units: 0.0 is item 0, 1.0 is item 1.
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
    value: widget.selected.toDouble(),
  );

  @override
  void didUpdateWidget(LiquidSelectionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      // Start from where the capsule is NOW and with the speed it has, so a
      // second tap mid-flight turns the liquid around instead of restarting.
      _position.animateWith(
        SpringSimulation(
          liquidSpring,
          _position.value,
          widget.selected.toDouble(),
          _position.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 64) / widget.count;
        final restWidth = itemWidth - 2 * widget.inset;
        final restHeight = widget.height - 2 * widget.inset;
        return SizedBox(
          width: double.infinity,
          height: widget.height,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Center(
                child: SizedBox(
                  width: constraints.maxWidth - 64,
                  child: LiquidGlassLens(
                    style: widget.barStyle,
                    touch: widget.touch,
                    child: Row(
                      children: [
                        for (var i = 0; i < widget.count; i++)
                          SizedBox(
                            width: itemWidth,
                            height: widget.height,
                            child: widget.itemBuilder(context, i),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _position,
                builder: (context, _) {
                  // Item units per second; ~3 while crossing one item.
                  final speed = _position.velocity.abs();
                  final stretch = math.min(speed * 0.10, 0.45);
                  final width = restWidth * (1 + stretch);
                  final height = restHeight * (1 - stretch * 0.35);
                  final centerX = (_position.value + 0.5) * itemWidth + 32;
                  return Positioned(
                    left: centerX - width / 2,
                    top: (widget.height - height) / 2,
                    width: width,
                    height: height,
                    child: LiquidGlassLens(
                      style: widget.capsuleStyle,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Opens [builder]'s content in a dialog route that pours out of [origin]
/// (global coordinates, typically the centre of the button that opened it):
/// it starts as a flattened blob at that point and grows into place with a
/// small overshoot, and reverses on close.
///
/// This is not `showLiquidGlassDialog` from the package on purpose: that helper
/// asserts on Flutter's own `MaterialLocalizations`, which a `material_ui` app
/// does not provide. The glass scales and fades to nothing on the way out so
/// the window fully disappears; at opacity 1 no extra layer is painted.
Future<T?> showLiquidDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required String? barrierLabel,
  Offset? origin,
  bool barrierDismissible = true,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierLabel: barrierLabel,
    barrierDismissible: barrierDismissible,
    barrierColor: const Color(0x66000000),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260),
    pageBuilder: (context, animation, secondaryAnimation) =>
        SafeArea(child: builder(context)),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final size = MediaQuery.sizeOf(context);
      final anchor = origin == null || size.isEmpty
          ? Alignment.center
          : Alignment(
              (origin.dx / size.width * 2 - 1).clamp(-1.0, 1.0).toDouble(),
              (origin.dy / size.height * 2 - 1).clamp(-1.0, 1.0).toDouble(),
            );
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      return AnimatedBuilder(
        animation: curved,
        child: child,
        builder: (context, child) {
          final raw = curved.value;
          final t = raw.clamp(0.0, 1.0);
          final leaving =
              animation.status == AnimationStatus.reverse ||
              animation.status == AnimationStatus.dismissed;
          // Enter as a drop spreading out (with a small overshoot); leave by
          // collapsing all the way to zero so the window fully disappears.
          final scaleX = leaving ? t : 0.55 + 0.45 * raw;
          final scaleY = leaving ? t : 0.30 + 0.70 * raw;
          return Opacity(
            opacity: t,
            child: Transform.scale(
              scaleX: scaleX,
              scaleY: scaleY,
              alignment: anchor,
              child: child,
            ),
          );
        },
      );
    },
  );
}
