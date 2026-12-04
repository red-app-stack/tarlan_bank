// ===========================================================================
// Shell hero
// ===========================================================================
//
// Why not Flutter's `Hero`? A Hero only flies between two routes of the SAME
// Navigator. The shell top bar lives in AppShell, outside the navigator that
// holds the pages, so a stock Hero on the top-bar avatar never finds a partner
// on the profile page. ShellHero keeps the Hero idea (same tag on both ends,
// the element flies in the root overlay while the page transitions) but pairs
// elements through a registry, so it works across that boundary and between
// any two pages. Use it exactly like Hero: wrap, give both ends the same tag.

import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:material_ui/material_ui.dart';

/// Tags shared by the shell top bar, the profile screen and any screen that
/// shows the user avatar.
abstract final class ShellHeroTags {
  static const avatar = 'shell-hero-avatar';
  static const greeting = 'shell-hero-greeting';
  static const name = 'shell-hero-name';
}

typedef ShellHeroShuttle = Widget Function(
  BuildContext context,
  double t, // 0 = at the source, 1 = at the destination
  ShellHero from,
  ShellHero to,
);

final Map<Object, List<_ShellHeroState>> _shellHeroes = {};

class ShellHero extends StatefulWidget {
  const ShellHero({
    super.key,
    required this.tag,
    required this.child,
    this.flightChild,
    this.shuttle,
    this.data,
  });

  final Object tag;
  final Widget child;

  /// What flies instead of [child] (e.g. a light copy of a stateful widget).
  /// It is laid out with tight constraints, so it must adapt to its size.
  final Widget? flightChild;

  /// Custom in-flight widget, e.g. text with an interpolated style.
  final ShellHeroShuttle? shuttle;

  /// Free payload read by [shuttle] of either end.
  final Object? data;

  static Widget _defaultShuttle(
    BuildContext context,
    double t,
    ShellHero from,
    ShellHero to,
  ) => to.flightChild ?? to.child;

  @override
  State<ShellHero> createState() => _ShellHeroState();
}

class _ShellHeroState extends State<ShellHero> {
  static const Curve _curve = Curves.easeInOutCubic;

  final ValueNotifier<bool> _hidden = ValueNotifier<bool>(false);
  ModalRoute<dynamic>? _route;
  Animation<double>? _anim;
  OverlayEntry? _entry;
  RenderBox? _overlayBox;
  bool _startQueued = false;
  bool _disposed = false;

  // Remembered between flights so the way back works even when the source has
  // been unmounted meanwhile (the top bar is removed while a page is open).
  _ShellHeroState? _from;
  ShellHero? _fromWidget;
  Rect? _fromRect;

  @override
  void initState() {
    super.initState();
    (_shellHeroes[widget.tag] ??= []).add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _route)) return;
    _anim?.removeStatusListener(_onStatus);
    _route = route;
    _anim = route?.animation;
    _anim?.addStatusListener(_onStatus);
    if (_anim?.status == AnimationStatus.forward) _queueStart();
  }

  @override
  void dispose() {
    _anim?.removeStatusListener(_onStatus);
    _endFlight();
    _disposed = true;
    final list = _shellHeroes[widget.tag];
    list?.remove(this);
    if (list != null && list.isEmpty) _shellHeroes.remove(widget.tag);
    _hidden.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    switch (status) {
      case AnimationStatus.forward:
        if (_entry == null) _queueStart();
      case AnimationStatus.reverse:
        // Popping: the page is already laid out, fly back right away. The
        // status can flip while the Navigator is rebuilding its pages (e.g. a
        // page replaced by go/pushReplacement), where hiding an end and
        // inserting the overlay entry would mark widgets dirty mid-build.
        _whenSafe(() {
          if (_entry == null && mounted) _beginFlight();
        });
      case AnimationStatus.completed:
      case AnimationStatus.dismissed:
        _endFlight(immediate: true);
    }
  }

  /// Runs [fn] now, or right after the frame when the framework is in the
  /// middle of building/laying out (mutating notifiers or the overlay then
  /// throws "setState() called during build").
  void _whenSafe(VoidCallback fn) {
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fn());
    } else {
      fn();
    }
  }

  // Forward flights start after the first frame of the new page, when the
  // destination has a size to measure.
  void _queueStart() {
    if (_startQueued) return;
    _startQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startQueued = false;
      if (mounted) _beginFlight();
    });
  }

  _ShellHeroState? _findPartner() {
    final list = _shellHeroes[widget.tag];
    if (list == null) return null;
    for (var i = list.length - 1; i >= 0; i--) {
      final s = list[i];
      if (identical(s, this) || !s.mounted || s._hidden.value) continue;
      if (identical(s._route, _route)) continue;
      final a = s._route?.animation;
      if (a != null && a.status != AnimationStatus.completed) continue;
      return s;
    }
    return null;
  }

  Rect? _globalRect(RenderBox overlayBox) {
    if (!mounted) return null;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    if (!overlayBox.attached) return null;
    return MatrixUtils.transformRect(
      ro.getTransformTo(overlayBox),
      Offset.zero & ro.size,
    );
  }

  void _beginFlight() {
    final anim = _anim;
    if (_entry != null || anim == null) return;
    if (anim.status == AnimationStatus.completed ||
        anim.status == AnimationStatus.dismissed) {
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final box = overlay?.context.findRenderObject();
    if (overlay == null || box is! RenderBox) return;

    final partner = _findPartner();
    if (partner != null) {
      final rect = partner._globalRect(box);
      if (rect != null) {
        _from = partner;
        _fromWidget = partner.widget;
        _fromRect = rect;
        partner._hidden.value = true;
      }
    }
    if (_fromWidget == null || _fromRect == null) return;

    _overlayBox = box;
    _hidden.value = true;
    anim.addListener(_onTick);
    _entry = OverlayEntry(builder: _buildFlight);
    overlay.insert(_entry!);
  }

  void _onTick() {
    final entry = _entry;
    if (entry == null) return;
    // The source may have been rebuilt or replaced (top bar toggling).
    final from = _from;
    if (from == null || !from.mounted) {
      final adopted = _findPartner();
      if (adopted != null) {
        _from = adopted;
        _fromWidget = adopted.widget;
        adopted._hidden.value = true;
      }
    }
    entry.markNeedsBuild();
  }

  Widget _buildFlight(BuildContext context) {
    final anim = _anim;
    final box = _overlayBox;
    final fromWidget = _fromWidget;
    if (anim == null || box == null || fromWidget == null) {
      return const SizedBox.shrink();
    }
    final from = _from;
    if (from != null && from.mounted) {
      _fromRect = from._globalRect(box) ?? _fromRect;
    }
    final fromRect = _fromRect;
    final toRect = _globalRect(box);
    if (fromRect == null || toRect == null) return const SizedBox.shrink();

    final t = _curve.transform(anim.value.clamp(0.0, 1.0));
    final rect = Rect.lerp(fromRect, toRect, t)!;
    final shuttle = widget.shuttle ?? ShellHero._defaultShuttle;
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: Material(
          type: MaterialType.transparency,
          child: shuttle(context, t, fromWidget, widget),
        ),
      ),
    );
  }

  void _endFlight({bool immediate = false}) {
    _anim?.removeListener(_onTick);
    final entry = _entry;
    final from = _from;
    _entry = null;
    _from = null;
    if (entry == null && from == null && !_hidden.value) return;

    void swap() {
      if (entry != null) {
        entry.remove();
        entry.dispose();
      }
      if (!_disposed && _hidden.value) _hidden.value = false;
      if (from != null && from.mounted && from._hidden.value) {
        from._hidden.value = false;
      }
    }

    if (immediate) {
      _whenSafe(swap);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => swap());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _hidden,
      child: widget.child,
      builder: (_, hidden, child) =>
          Opacity(opacity: hidden ? 0.0 : 1.0, child: child),
    );
  }
}

/// A [Text] that flies between two ShellHero ends with an interpolated style.
/// The text swaps at mid-flight, so "John D." can become a multi-line name.
class ShellHeroText extends StatelessWidget {
  const ShellHeroText(
    this.text, {
    super.key,
    required this.tag,
    required this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
  });

  final String text;
  final Object tag;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final TextAlign? textAlign;

  Widget _text(String value, TextStyle? s, int? lines) => Text(
    value,
    style: s,
    maxLines: lines,
    overflow: overflow,
    textAlign: textAlign,
  );

  static Widget _shuttle(
    BuildContext context,
    double t,
    ShellHero from,
    ShellHero to,
  ) {
    final a = from.data;
    final b = to.data;
    if (a is! ShellHeroText || b is! ShellHeroText) return to.child;

    final style = TextStyle.lerp(a.style, b.style, t);

    // Natural size, pinned to the flight rect's top-left. The rect only
    // positions the text; it never constrains it, so nothing can wrap,
    // ellipsize or clip when the rect is a pixel too narrow.
    Widget label(String text) => OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: 0,
      maxWidth: double.infinity,
      minHeight: 0,
      maxHeight: double.infinity,
      child: Text(
        text,
        style: style,
        softWrap: false, // explicit '\n' in names still breaks lines
        overflow: TextOverflow.visible,
        textAlign: b.textAlign,
      ),
    );

    if (a.text == b.text) return label(a.text);

    // Different strings ("John D." vs "John\nDoe"): crossfade around mid-flight.
    final k = Curves.easeInOut.transform(((t - 0.35) / 0.3).clamp(0.0, 1.0));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Opacity(opacity: 1 - k, child: label(a.text)),
        Opacity(opacity: k, child: label(b.text)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellHero(
      tag: tag,
      data: this,
      shuttle: _shuttle,
      child: _text(text, style, maxLines),
    );
  }
}
