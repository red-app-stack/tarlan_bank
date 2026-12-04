// Blur + scale + fade page transition that is safe for liquid_glass_easy.
//
// BACKDROP COVER (also what keeps glass from going black while a page fades)
// All screens are transparent: the one live background sits in AppShell,
// behind the navigator. A page that arrives with go() does not get the old
// page animated out; the old page just stays underneath until the transition
// ends and is then removed, which used to show as a sudden vanish.
//
// While a page is itself transitioning (arriving, or being popped) it now
// paints a cover UNDER its content: the live background, drawn from the very
// same shared vertex buffers (MeshBackdropController.paintBackdrop), so it
// matches the real background pixel for pixel, parallax and layout morphs
// included. Cover and page fade/blur together as one group (the glass only
// ever sees an opaque background behind it), and when the transition ends the
// cover disappears onto the identical real background: nothing to notice.
// No second mesh instance exists; only a transient draw of the same buffers.

import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/widgets/mesh_background.dart'
    show MeshBackdropContext, MeshBackdropController;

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

  // Used by MaterialPage / MaterialPageRoute through
  // ThemeData.pageTransitionsTheme (ignored by glassPage, which sets its own).
  @override
  Duration get transitionDuration => _enterDuration;

  @override
  Duration get reverseTransitionDuration => _exitDuration;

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

/// Page for a scrim that must be at full strength from its first frame (the
/// loading screen): NO enter transition, so nothing fades or blurs in.
///
/// It still gets a reverse duration. When the router hands off with go(), the
/// next page animates in (see [glassPage]) while this one stays underneath
/// unchanged; the arriving page is opaque by the time it passes ~65%, so the
/// scrim is never seen disappearing. With a zero reverse duration the scrim
/// would be removed on the first frame and the app would flash from blurred to
/// sharp before the new page fades in.
CustomTransitionPage<void> loadingPage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: Duration.zero,
    // Must outlive the arriving page's enter animation.
    reverseTransitionDuration: _enterDuration,
    transitionsBuilder: (_, _, _, child) => child,
  );
}

double _ease(Animation<double> a) =>
    (a.status == AnimationStatus.reverse
            ? Curves.easeInCubic
            : Curves.easeOutCubic)
        .transform(a.value);

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// [cover]: paint the live background under the page whenever its fade/blur
/// layer is active (see the header). Needed for routes AND for the tab
/// branches: liquid glass samples what is behind it INSIDE the same layer,
/// and a transparent page leaves nothing there, so the glass renders black.
Widget _liquidTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child, {
  bool cover = true,
}) {
  final backdrop = cover ? context.meshBackdrop : null;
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
            // Same two children every frame (only slot 0 changes), so the
            // page and its glass keep their state.
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Not scaled: it must stay aligned with the real background.
                if (backdrop != null && !animation.isCompleted)
                  _BackdropCover(controller: backdrop)
                else
                  const SizedBox.shrink(),
                Transform.scale(scale: scale, child: page),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// The live background, painted from the shared mesh buffers. Aligns itself
/// to the real background box, so it matches it wherever the navigator sits.
class _BackdropCover extends StatelessWidget {
  const _BackdropCover({required this.controller});

  final MeshBackdropController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BackdropCoverPainter(controller, context),
      ),
    );
  }
}

class _BackdropCoverPainter extends CustomPainter {
  _BackdropCoverPainter(this.controller, this.context)
    : super(repaint: Listenable.merge([controller, controller.parallax]));

  final MeshBackdropController controller;
  final BuildContext context;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = controller.backgroundBox;
    var offset = Offset.zero;
    var bgSize = size;
    if (bg != null) {
      bgSize = bg.size;
      if (context.mounted) {
        final ro = context.findRenderObject();
        if (ro is RenderBox && ro.attached) {
          offset = ro.localToGlobal(Offset.zero, ancestor: bg);
        }
      }
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(-offset.dx, -offset.dy);
    controller.paintBackdrop(canvas, bgSize);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropCoverPainter old) => old.controller != controller;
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
