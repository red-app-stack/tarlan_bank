// Blur + scale + fade page transition that is safe for liquid_glass_easy.

import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/widgets/mesh_background.dart';

// Tuning -------------------------------------------------------------------
const Duration _enterDuration = Duration(milliseconds: 420);
const Duration _exitDuration = Duration(milliseconds: 320);

/// Incoming page starts a little small and blurred, and settles to 1.0 / 0.
const double _enterScale = 0.94;
const double _enterBlur = 16; // sigma; set 0 to drop blur (cheapest)

/// A covered page swells slightly and blurs away as the new one arrives.
const double _exitScale = 1.05;
const double _exitBlur = 12;

class GlassSafeTransitions extends PageTransitionsBuilder {
  const GlassSafeTransitions();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _liquidTransition(context, animation, secondaryAnimation, child);
}

CustomTransitionPage<void> glassPage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: _enterDuration,
    reverseTransitionDuration: _exitDuration,
    opaque: true,
    transitionsBuilder: _liquidTransition,
  );
}

double _ease(Animation<double> a) =>
    (a.status == AnimationStatus.reverse
            ? Curves.easeInCubic
            : Curves.easeOutCubic)
        .transform(a.value);

double _lerp(double a, double b, double t) => a + (b - a) * t;

Widget _liquidTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  return AnimatedBuilder(
    animation: Listenable.merge([animation, secondaryAnimation]),
    // The page itself is built once and handed through untouched.
    child: child,
    builder: (context, page) {
      // t: this page arriving (0 -> 1). s: this page being covered (0 -> 1).
      final t = _ease(animation);
      final s = _ease(secondaryAnimation);

      final inOpacity = const Interval(
        0,
        .65,
        curve: Curves.easeOut,
      ).transform(t);
      final inBlur =
          _enterBlur *
          (1 - const Interval(0, .85, curve: Curves.easeOut).transform(t));
      final inScale = _lerp(_enterScale, 1, t);

      // Leaves fast, so old elements are gone before the new ones are strong.
      final outOpacity =
          1 - const Interval(0, .45, curve: Curves.easeIn).transform(s);
      final outBlur = _exitBlur * const Interval(0, .8).transform(s);
      final outScale = _lerp(1, _exitScale, s);

      final opacity = (inOpacity * outOpacity).clamp(0.0, 1.0);
      final sigma = math.max(inBlur, outBlur);
      final scale = inScale * outScale;

      final busy = !animation.isCompleted || !secondaryAnimation.isDismissed;
      // Mesh only while something is actually animating on this page.
      final needsBackdrop =
          !animation.isCompleted || secondaryAnimation.isAnimating;

      return IgnorePointer(
        ignoring: busy,
        child: Opacity(
          opacity: opacity, // 1.0 => no layer at all; 0.0 => not painted
          child: ImageFiltered(
            enabled: sigma > 0.05,
            imageFilter: ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              // clamp: otherwise the blur fades the screen edges to transparent.
              tileMode: TileMode.clamp,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Slot 0 swaps; slot 1 keeps its element, so page state survives.
                if (needsBackdrop)
                  const MeshBackground(
                    seed: 0, // must match MainShell's seed
                    animateOnOpen: false,
                    child: SizedBox.expand(),
                  )
                else
                  const SizedBox.shrink(),
                // Scale only the content, not the mesh, so the mesh stays
                // pixel-aligned with the shell's mesh behind it.
                Transform.scale(scale: scale, child: page),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class GlassBranchContainer extends StatefulWidget {
  const GlassBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<GlassBranchContainer> createState() => _GlassBranchContainerState();
}

class _GlassBranchContainerState extends State<GlassBranchContainer>
    with TickerProviderStateMixin {
  late final List<AnimationController> _enter; // the "animation" role
  late final List<AnimationController> _cover; // the "secondaryAnimation" role
  late final List<int> _order; // paint order, last is on top

  @override
  void initState() {
    super.initState();
    final count = widget.children.length;

    _enter = List.generate(
      count,
      (_) => AnimationController(
        vsync: this,
        duration: _enterDuration,
        value: 1, // no animation on first show
      ),
    );

    _cover = List.generate(
      count,
      (_) => AnimationController(vsync: this, duration: _enterDuration)
        ..addStatusListener((status) {
          // Rebuild so the branch that finished leaving goes offstage.
          if (status == AnimationStatus.completed && mounted) setState(() {});
        }),
    );

    _order = List.generate(count, (i) => i)
      ..remove(widget.currentIndex)
      ..add(widget.currentIndex);
  }

  @override
  void didUpdateWidget(GlassBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final from = oldWidget.currentIndex;
    final to = widget.currentIndex;
    if (from == to) return;

    _order
      ..remove(to)
      ..add(to);

    _cover[to]
      ..stop()
      ..value = 0;
    _enter[to].forward(from: 0);
    _cover[from].forward(from: 0);
  }

  @override
  void dispose() {
    for (final controller in [..._enter, ..._cover]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [for (final i in _order) _branch(context, i)],
    );
  }

  Widget _branch(BuildContext context, int i) {
    final visible = i == widget.currentIndex || _cover[i].isAnimating;

    // Same widget shape every build, so branch and glass state survive.
    return Offstage(
      key: ValueKey(i), // lets the Stack reorder without remounting
      offstage: !visible,
      child: TickerMode(
        enabled: visible,
        child: _liquidTransition(
          context,
          _enter[i],
          _cover[i],
          widget.children[i],
        ),
      ),
    );
  }
}
