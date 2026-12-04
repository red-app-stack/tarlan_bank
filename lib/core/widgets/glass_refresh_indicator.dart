import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/theme/glass_settings.dart';

/// Drives a [GlassRefreshIndicator] from code, with no scroll gesture.
///
/// Create one next to the indicator and pass it as `controller`, or let
/// descendants find it with [GlassRefreshScope.maybeOf] (the indicator always
/// provides one, so screens below it need no wiring).
class GlassRefreshController {
  _GlassRefreshIndicatorState? _state;

  /// Whether an indicator is currently mounted with this controller.
  bool get isAttached => _state != null;

  /// Whether the spinner is showing (pulled, [refresh]ed or [hold]ing).
  bool get isRefreshing => _state?._isRefreshing ?? false;

  /// Runs the indicator's own `onRefresh`, exactly as if the user had pulled.
  /// Completes when the refresh (including its minimum duration) is done.
  Future<void> refresh() => _state?._startRefresh() ?? Future<void>.value();

  /// Shows the spinner WITHOUT running `onRefresh`, for work that is already
  /// in progress elsewhere (e.g. the auth check behind the loading screen).
  ///
  /// Returns a release callback. The spinner leaves once every hold is
  /// released and no pull-refresh is running. Calling release twice is a
  /// no-op, and both calls are safe from `initState` / `dispose`: the visual
  /// change is applied after the current frame.
  VoidCallback hold() => _state?._hold() ?? () {};
}

/// Exposes the nearest [GlassRefreshIndicator]'s controller to its subtree.
class GlassRefreshScope extends InheritedWidget {
  const GlassRefreshScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final GlassRefreshController controller;

  /// The nearest indicator's controller, or null when there is none.
  /// Does not subscribe the caller to changes.
  static GlassRefreshController? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<GlassRefreshScope>()
      ?.controller;

  @override
  bool updateShouldNotify(GlassRefreshScope oldWidget) =>
      controller != oldWidget.controller;
}

class GlassRefreshIndicator extends StatefulWidget {
  const GlassRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.controller,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.triggerOffset = 150,
    this.maxDragOffset = 250,
    this.topOffset = 72,
    this.duration = 1,
  });

  final Widget child;
  final Future<void> Function() onRefresh;

  /// Optional handle for starting / holding the indicator from code. Without
  /// one the indicator still creates its own, reachable via
  /// [GlassRefreshScope.maybeOf].
  final GlassRefreshController? controller;
  final ScrollNotificationPredicate notificationPredicate;
  final double triggerOffset;
  final double maxDragOffset;
  final double topOffset;
  final int duration;

  @override
  State<GlassRefreshIndicator> createState() => _GlassRefreshIndicatorState();
}

class _GlassRefreshIndicatorState extends State<GlassRefreshIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flyBackController;
  Animation<double>? _flyBackAnimation;
  GlassRefreshController? _ownController;

  double _dragDistance = 0;
  bool _isDragging = false;

  /// The spinner is showing. True while a pull-refresh runs OR any hold is
  /// active; kept in sync by [_syncSpinner].
  bool _isRefreshing = false;
  bool _hapticFired = false;

  /// A pull / programmatic refresh is running its `onRefresh`.
  bool _pullRunning = false;

  /// Outstanding [GlassRefreshController.hold] calls.
  int _holds = 0;

  GlassRefreshController get _controller =>
      widget.controller ?? (_ownController ??= GlassRefreshController());

  @override
  void initState() {
    super.initState();
    _flyBackController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
        )..addListener(() {
          if (_flyBackAnimation != null && mounted) {
            setState(() {
              _dragDistance = _flyBackAnimation!.value;
            });
          }
        });
    _controller._state = this;
  }

  @override
  void didUpdateWidget(GlassRefreshIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final old = oldWidget.controller ?? _ownController;
      if (old?._state == this) old!._state = null;
      _controller._state = this;
    }
  }

  @override
  void dispose() {
    final c = widget.controller ?? _ownController;
    if (c?._state == this) c!._state = null;
    _flyBackController.dispose();
    super.dispose();
  }

  void _cancelFlyBack() {
    if (_flyBackController.isAnimating) {
      _flyBackController.stop();
    }
    _flyBackAnimation = null;
  }

  void _flyBackUp() {
    if (_dragDistance <= 0) {
      _dragDistance = 0;
      _hapticFired = false;
      return;
    }

    _cancelFlyBack();
    final startDistance = _dragDistance;
    _flyBackAnimation = Tween<double>(begin: startDistance, end: 0).animate(
      CurvedAnimation(parent: _flyBackController, curve: Curves.easeOutCubic),
    );
    _hapticFired = false;
    _flyBackController.forward(from: 0);
  }

  /// Slides the badge down to its resting spot when nothing was pulled (a
  /// programmatic refresh or a hold). A real pull is already at or past the
  /// trigger offset, so this is a no-op for it.
  void _flyIn() {
    final target = widget.triggerOffset;
    if (_dragDistance >= target) return;
    _cancelFlyBack();
    _flyBackAnimation = Tween<double>(begin: _dragDistance, end: target)
        .animate(
          CurvedAnimation(
            parent: _flyBackController,
            curve: Curves.easeOutCubic,
          ),
        );
    _flyBackController.forward(from: 0);
  }

  /// Runs [fn] after the current frame. Holds are released from `dispose`,
  /// where calling setState on an ancestor is not allowed.
  void _afterFrame(VoidCallback fn) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => fn())
      ..ensureVisualUpdate();
  }

  VoidCallback _hold() {
    _holds++;
    _afterFrame(_syncSpinner);
    var released = false;
    return () {
      if (released) return;
      released = true;
      _holds--;
      _afterFrame(_syncSpinner);
    };
  }

  /// Makes [_isRefreshing] match "a pull is running or a hold is active".
  /// Idempotent, so late / duplicated calls are harmless.
  void _syncSpinner() {
    if (!mounted) return;
    final wanted = _pullRunning || _holds > 0;
    if (wanted == _isRefreshing) return;
    if (wanted) {
      _cancelFlyBack();
      setState(() {
        _isRefreshing = true;
        _isDragging = false;
        _hapticFired = false;
      });
      _flyIn();
    } else {
      setState(() => _isRefreshing = false);
      _flyBackUp();
    }
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.notificationPredicate(notification) || _isRefreshing) {
      return false;
    }

    if (notification is ScrollStartNotification) {
      _cancelFlyBack();
      if (notification.dragDetails != null) {
        _isDragging = true;
      }
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null) {
        _isDragging = true;
        _cancelFlyBack();
      }

      if (notification.metrics.pixels <= 0 &&
          notification.scrollDelta != null &&
          notification.scrollDelta! < 0) {
        setState(() {
          _dragDistance = (_dragDistance - notification.scrollDelta!).clamp(
            0.0,
            widget.maxDragOffset,
          );
          if (_dragDistance >= widget.triggerOffset && !_hapticFired) {
            _hapticFired = true;
            HapticFeedback.selectionClick();
          } else if (_dragDistance < widget.triggerOffset) {
            _hapticFired = false;
          }
        });
      } else if (_dragDistance > 0 && notification.metrics.pixels > 0) {
        // User scrolled down into the list while indicator was partially out:
        // pull it up in sync with scroll rather than snapping away.
        setState(() {
          _dragDistance = (_dragDistance - notification.metrics.pixels).clamp(
            0.0,
            widget.maxDragOffset,
          );
          if (_dragDistance < widget.triggerOffset) {
            _hapticFired = false;
          }
        });
      }
    } else if (notification is OverscrollNotification) {
      if (notification.overscroll < 0) {
        _isDragging = true;
        _cancelFlyBack();
        setState(() {
          _dragDistance = (_dragDistance - notification.overscroll).clamp(
            0.0,
            widget.maxDragOffset,
          );
          if (_dragDistance >= widget.triggerOffset && !_hapticFired) {
            _hapticFired = true;
            HapticFeedback.mediumImpact();
          }
        });
      }
    } else if (notification is ScrollEndNotification) {
      final wasDragging = _isDragging;
      _isDragging = false;
      if (wasDragging && _dragDistance > 0) {
        if (_dragDistance >= widget.triggerOffset) {
          _startRefresh();
        } else {
          _flyBackUp();
        }
      }
    }

    return false;
  }

  Future<void> _startRefresh() async {
    if (_isRefreshing) return;
    _cancelFlyBack();
    final startedAt = DateTime.now();
    _pullRunning = true;
    setState(() {
      _isRefreshing = true;
      _isDragging = false;
      _hapticFired = false;
    });
    _flyIn();

    try {
      await widget.onRefresh();
      final elapsed = DateTime.now().difference(startedAt);
      final minDuration = Duration(seconds: widget.duration);
      if (elapsed < minDuration) {
        await Future<void>.delayed(minDuration - elapsed);
      }
    } finally {
      _pullRunning = false;
      // Leaves only if no hold is keeping the spinner up.
      _syncSpinner();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawProgress = (_dragDistance / widget.triggerOffset).clamp(0.0, 1.25);
    final pullProgress = Curves.easeOutCubic.transform(
      rawProgress.clamp(0.0, 1.0),
    );

    final safeTop = MediaQuery.paddingOf(context).top;
    const indicatorSize = 44.0;
    final hiddenTop = -indicatorSize - safeTop - 16;
    final restingTop = safeTop + widget.topOffset;
    // While refreshing, _dragDistance is held at (or animating to) the trigger
    // offset, so this lands on restingTop and slides in from above when the
    // refresh was started from code rather than by a pull.
    final currentTop = hiddenTop + ((restingTop - hiddenTop) * pullProgress);

    // Stay visible while sliding up; only fade out once tucked back past hiddenTop.
    final visibilityProgress = ((currentTop - hiddenTop) / 18.0).clamp(
      0.0,
      1.0,
    );

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GlassRefreshScope(controller: _controller, child: widget.child),
          Positioned(
            top: currentTop,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.topCenter,
                child: Opacity(
                  opacity: _isRefreshing ? 1.0 : visibilityProgress,
                  child: Transform.scale(
                    scale: _isRefreshing ? 1.0 : 0.75 + (0.25 * pullProgress),
                    child: _GlassSpinnerBadge(
                      size: indicatorSize,
                      pullProgress: pullProgress,
                      isRefreshing: _isRefreshing,
                      theme: theme,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassSpinnerBadge extends StatelessWidget {
  const _GlassSpinnerBadge({
    required this.size,
    required this.pullProgress,
    required this.isRefreshing,
    required this.theme,
  });

  final double size;
  final double pullProgress;
  final bool isRefreshing;
  final ThemeData theme;

  static const _shape = LiquidGlassShape.continuousRoundedRectangle(
    cornerRadius: 22,
  );

  @override
  Widget build(BuildContext context) {
    final spinnerColor = theme.colorScheme.primary;

    return SizedBox(
      width: size,
      height: size,
      child: LiquidGlassLens(
        style: themedGlassStyle(theme, shape: _shape, blur: shellGlassBlur),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: isRefreshing
                ? CircularProgressIndicator(
                    value: isRefreshing
                        ? null
                        : (pullProgress * 0.85).clamp(0.10, 0.85),
                    strokeWidth: 2.4,
                    strokeAlign: BorderSide.strokeAlignInside,
                    strokeCap: StrokeCap.round,
                    color: spinnerColor,
                    backgroundColor: spinnerColor.withValues(alpha: 0.15),
                  )
                : Transform.rotate(
                    angle: pullProgress * math.pi * 1.5,
                    child: CircularProgressIndicator(
                      value: isRefreshing
                          ? null
                          : (pullProgress * 0.85).clamp(0.10, 0.85),
                      strokeWidth: 2.4,
                      strokeAlign: BorderSide.strokeAlignInside,
                      strokeCap: StrokeCap.round,
                      color: spinnerColor,
                      backgroundColor: spinnerColor.withValues(alpha: 0.15),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
