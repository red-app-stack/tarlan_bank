import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/router/app_navigation.dart'
    show rootNavigatorKey;
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/theme/theme_extension.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';

/// Info accent (blue): not part of the theme ColorScheme, so it lives here.
const Color snackBarInfoAccent = Color(0xFF4A9BF5);

/// Snackbar modes with preset glass tints and icons.
enum GlassSnackBarMode { info, success, warning, error, custom }

/// Glass snackbar API.
///
/// Initialise once from the router so callers outside a widget tree (services,
/// notification handlers) can still show a message. Inside a widget, the
/// [showAppSnackBar] helper keeps working with its existing signature.
class AppSnackBar {
  static GlobalKey<NavigatorState>? _navigatorKey;

  static void init(GlobalKey<NavigatorState> key) => _navigatorKey = key;

  static void initFromRouter(GoRouter router) =>
      _navigatorKey = router.routerDelegate.navigatorKey;

  static BuildContext? get context => _navigatorKey?.currentContext;

  static void info(
    String message, {
    String? title,
    bool fromTop = false,
    Duration? duration,
  }) {
    final ctx = context;
    final cs = ctx == null ? null : Theme.of(ctx).colorScheme;
    _show(
      ctx,
      message,
      title: title,
      backgroundColor: snackBarInfoAccent,
      foregroundColor: cs?.onSurface,
      iconAsset: AppIcons.info,
      fromTop: fromTop,
      duration: duration,
    );
  }

  static void success(
    String message, {
    String? title,
    bool fromTop = false,
    Duration? duration,
  }) {
    final ctx = context;
    final cs = ctx == null ? null : Theme.of(ctx).colorScheme;
    _show(
      ctx,
      message,
      title: title,
      backgroundColor: cs?.primary,
      foregroundColor: cs?.onPrimaryContainer,
      iconAsset: AppIcons.check,
      fromTop: fromTop,
      duration: duration,
    );
  }

  static void warning(
    String message, {
    String? title,
    bool fromTop = false,
    Duration? duration,
  }) {
    final ctx = context;
    final theme = ctx == null ? null : Theme.of(ctx);
    final cs = theme?.colorScheme;
    final extra = theme?.extension<Extra>();
    _show(
      ctx,
      message,
      title: title,
      backgroundColor: extra?.accentContainer ?? fallbackNotificationColor,
      foregroundColor: cs?.onSurface,
      iconAsset: AppIcons.warning,
      fromTop: fromTop,
      duration: duration,
    );
  }

  static void error(
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    bool fromTop = false,
    Duration? duration,
  }) {
    final ctx = context;
    final cs = ctx == null ? null : Theme.of(ctx).colorScheme;
    _show(
      ctx,
      message,
      title: title,
      backgroundColor: cs?.error,
      foregroundColor: cs?.onError,
      iconAsset: AppIcons.error,
      actionLabel: actionLabel,
      onAction: onAction,
      fromTop: fromTop,
      duration: duration,
    );
  }

  /// Alias for [error] for callers that say "failure" instead of "error".
  static void failure(
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    bool fromTop = false,
    Duration? duration,
  }) => error(
    message,
    title: title,
    actionLabel: actionLabel,
    onAction: onAction,
    fromTop: fromTop,
    duration: duration,
  );

  /// Dismisses the currently visible snackbar (if any) with its exit animation.
  static void dismissCurrent() => _activeSnackBar?.dismiss();

  /// Fully custom glass: tint, foreground, icon, title and action are yours.
  static void custom({
    BuildContext? context,
    required String message,
    String? title,
    Color? backgroundColor,
    Color? foregroundColor,
    Color? titleColor,
    String? iconAsset,
    String? actionLabel,
    VoidCallback? onAction,
    bool fromTop = false,
    double? endPositionOffset,
    Duration? duration,
    Duration? animationDuration,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
  }) {
    _show(
      context ?? AppSnackBar.context,
      message,
      title: title,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      titleColor: titleColor,
      iconAsset: iconAsset,
      actionLabel: actionLabel,
      onAction: onAction,
      fromTop: fromTop,
      endPositionOffset: endPositionOffset,
      duration: duration,
      animationDuration: animationDuration,
      margin: margin,
      padding: padding,
    );
  }

  static void _show(
    BuildContext? ctx,
    String message, {
    String? title,
    Color? backgroundColor,
    Color? foregroundColor,
    Color? titleColor,
    String? iconAsset,
    String? actionLabel,
    VoidCallback? onAction,
    bool fromTop = false,
    double? endPositionOffset,
    Duration? duration,
    Duration? animationDuration,
    EdgeInsetsGeometry? margin,
    EdgeInsetsGeometry? padding,
  }) {
    if (ctx == null) return;
    showAppSnackBar(
      ctx,
      message: message,
      title: title,
      iconAsset: iconAsset,
      backgroundColor: backgroundColor,
      textColor: foregroundColor,
      titleColor: titleColor,
      actionLabel: actionLabel,
      onActionPressed: onAction,
      fromTop: fromTop,
      endPositionOffset: endPositionOffset,
      duration: duration ?? const Duration(seconds: 3),
      animationDuration: animationDuration ?? const Duration(milliseconds: 400),
      margin: margin,
      padding: padding,
    );
  }
}

/// Handle to the one snackbar that is currently allowed to be on screen.
class _ActiveSnackBar {
  _ActiveSnackBar(this.key, this.entry);

  final GlobalKey<_GlassSnackBarState> key;
  final OverlayEntry entry;
  bool _removed = false;

  /// Starts the exit animation. If the widget has not been built yet (two
  /// snackbars requested in the same frame) there is nothing to animate, so
  /// the entry is removed right away.
  void dismiss() {
    final state = key.currentState;
    if (state != null) {
      state.dismiss();
    } else {
      remove();
    }
  }

  void remove() {
    if (_removed) return;
    _removed = true;
    entry.remove();
  }
}

_ActiveSnackBar? _activeSnackBar;

void showAppSnackBar(
  BuildContext context, {
  required String message,
  String? title,
  String? iconAsset,
  Duration duration = const Duration(seconds: 2),
  EdgeInsetsGeometry? padding,
  EdgeInsetsGeometry? margin,
  Color? backgroundColor,
  Color? textColor,
  Color? titleColor,
  double? elevation,
  double? borderRadius,
  String? actionLabel,
  VoidCallback? onActionPressed,
  bool fromTop = false,
  double? endPositionOffset,
  Duration animationDuration = const Duration(milliseconds: 400),
}) {
  // The root overlay sits above the shell (including its top bar and bottom
  // nav). A nested branch overlay would paint the snackbar under that chrome.
  final overlay =
      rootNavigatorKey.currentState?.overlay ?? Overlay.maybeOf(context);
  if (overlay == null) return;

  // Never stack: the previous snackbar starts leaving immediately.
  _activeSnackBar?.dismiss();

  final theme = Theme.of(context);
  final cs = theme.colorScheme;
  final tint = backgroundColor ?? cs.surfaceContainerHigh;
  final foreground = textColor ?? cs.onSurface;
  final titleForeground = titleColor ?? cs.onSurfaceVariant;
  final endOffset = fromTop
      ? endPositionOffset ?? 2
      : endPositionOffset == null
      ? 0.0
      : -endPositionOffset;

  final content = Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    spacing: 12,
    children: [
      if (iconAsset != null)
        AppIcons.svg(iconAsset, size: 20, color: backgroundColor ?? foreground),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            if (title != null)
              Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: titleForeground,
                  fontWeight: FontWeight.w700,
                ),
              ),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
            ),
          ],
        ),
      ),
      if (actionLabel != null && onActionPressed != null)
        LiquidPress(
          onTap: onActionPressed,
          semanticLabel: actionLabel,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              actionLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
    ],
  );

  final effectiveMargin =
      margin ??
      EdgeInsets.fromLTRB(16, 12, 16, kBottomNavigationBarHeight + 16);

  final key = GlobalKey<_GlassSnackBarState>();
  late final _ActiveSnackBar active;
  final entry = OverlayEntry(
    builder: (_) => _GlassSnackBar(
      key: key,
      content: content,
      theme: theme,
      tint: tint,
      radius: borderRadius ?? 20,
      margin: effectiveMargin,
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      fromTop: fromTop,
      endPositionOffset: endOffset,
      animationDuration: animationDuration,
      displayDuration: duration,
      onDismissed: () {
        active.remove();
        if (identical(_activeSnackBar, active)) _activeSnackBar = null;
      },
    ),
  );
  active = _ActiveSnackBar(key, entry);
  _activeSnackBar = active;
  overlay.insert(entry);
}

class _GlassSnackBar extends StatefulWidget {
  const _GlassSnackBar({
    super.key,
    required this.content,
    required this.theme,
    required this.tint,
    required this.radius,
    required this.margin,
    required this.padding,
    required this.fromTop,
    required this.endPositionOffset,
    required this.animationDuration,
    required this.displayDuration,
    required this.onDismissed,
  });

  final Widget content;
  final ThemeData theme;
  final Color tint;
  final double radius;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final bool fromTop;
  final double endPositionOffset;
  final Duration animationDuration;
  final Duration displayDuration;
  final VoidCallback onDismissed;

  @override
  State<_GlassSnackBar> createState() => _GlassSnackBarState();
}

class _GlassSnackBarState extends State<_GlassSnackBar>
    with TickerProviderStateMixin {
  // Slide in / slide out (timeout or replaced by a newer snackbar).
  late final AnimationController _controller = AnimationController(
    duration: widget.animationDuration,
    vsync: this,
  );
  late final Animation<Offset> _slide;

  // Drives the finger-follow release: spring back or fly off.
  late final AnimationController _dragController = AnimationController(
    vsync: this,
  )..addListener(_onDragTick);

  final GlobalKey _cardKey = GlobalKey();
  Timer? _timer;

  /// Offset actually painted (with rubber-band applied).
  Offset _drag = Offset.zero;

  /// Raw finger travel, used for the dismiss decision.
  Offset _raw = Offset.zero;

  Offset _dragFrom = Offset.zero;
  Offset _dragTo = Offset.zero;
  Curve _dragCurve = Curves.linear;

  bool _closing = false;

  /// -1 for top (dismiss by swiping up), +1 for bottom (swipe down).
  double get _dir => widget.fromTop ? -1.0 : 1.0;

  @override
  void initState() {
    super.initState();
    final begin = widget.fromTop ? const Offset(0, -1) : const Offset(0, 1);
    _slide =
        Tween<Offset>(
          begin: begin,
          end: Offset(0, widget.endPositionOffset),
        ).animate(
          CurvedAnimation(parent: _controller, curve: Curves.fastOutSlowIn),
        );
    _controller.forward();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.displayDuration, dismiss);
  }

  /// Plays the normal exit animation. Safe to call more than once.
  void dismiss() {
    if (_closing || !mounted) return;
    _beginClosing();
    _dragController.stop();
    _controller.reverse().then((_) => widget.onDismissed());
  }

  void _beginClosing() {
    _closing = true;
    _timer?.cancel();
    setState(() {});
  }

  // ---- drag handling -------------------------------------------------------

  void _onPanStart(DragStartDetails details) {
    if (_closing) return;
    _timer?.cancel();
    _dragController.stop();
    _raw = _drag;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_closing) return;
    _raw += details.delta;
    setState(() {
      _drag = Offset(
        _raw.dx,
        // Moving against the dismiss direction only rubber-bands.
        _raw.dy * _dir < 0 ? _raw.dy * 0.15 : _raw.dy,
      );
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_closing) return;
    final size = _cardKey.currentContext?.size ?? Size.zero;
    final v = details.velocity.pixelsPerSecond;

    if (_raw.dx.abs() >= _raw.dy.abs()) {
      final fast = v.dx.abs() > 700;
      final far = _raw.dx.abs() > size.width * 0.35;
      if (far || fast) {
        _flingHorizontally(fast ? v.dx.sign : _raw.dx.sign);
        return;
      }
    } else {
      final fast = v.dy * _dir > 600;
      final far = _raw.dy * _dir > size.height * 0.5;
      if (far || fast) {
        _flingVertically();
        return;
      }
    }
    _settle();
  }

  void _onPanCancel() {
    if (_closing) return;
    _settle();
  }

  /// Not dismissed: spring back and restart the auto-dismiss timer.
  void _settle() {
    _animateDrag(
      Offset.zero,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      onDone: _startTimer,
    );
  }

  void _flingHorizontally(double sign) {
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return dismiss();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final topLeft = box.localToGlobal(Offset.zero);
    final dx = sign > 0
        ? _drag.dx + (screenWidth - topLeft.dx) + 8
        : _drag.dx - (topLeft.dx + box.size.width) - 8;
    _flingTo(Offset(dx, _drag.dy));
  }

  void _flingVertically() {
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return dismiss();
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topLeft = box.localToGlobal(Offset.zero);
    final dy = widget.fromTop
        ? _drag.dy - (topLeft.dy + box.size.height) - 8
        : _drag.dy + (screenHeight - topLeft.dy) + 8;
    _flingTo(Offset(_drag.dx, dy));
  }

  void _flingTo(Offset target) {
    _beginClosing();
    _animateDrag(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeIn,
      onDone: widget.onDismissed,
    );
  }

  void _animateDrag(
    Offset target, {
    required Duration duration,
    required Curve curve,
    VoidCallback? onDone,
  }) {
    _dragController.stop();
    _dragFrom = _drag;
    _dragTo = target;
    _dragCurve = curve;
    _dragController.duration = duration;
    _dragController.forward(from: 0).then((_) {
      if (mounted) onDone?.call();
    });
  }

  void _onDragTick() {
    if (!mounted) return;
    setState(() {
      _drag = Offset.lerp(
        _dragFrom,
        _dragTo,
        _dragCurve.transform(_dragController.value),
      )!;
      _raw = _drag;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _dragController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shape = LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: widget.radius,
    );
    return Positioned.fill(
      child: Align(
        alignment: widget.fromTop
            ? Alignment.topCenter
            : Alignment.bottomCenter,
        child: SlideTransition(
          position: _slide,
          child: Padding(
            padding: widget.margin,
            child: IgnorePointer(
              // A snackbar that is already leaving can't be grabbed or tapped.
              ignoring: _closing,
              child: Transform.translate(
                offset: _drag,
                child: GestureDetector(
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  onPanCancel: _onPanCancel,
                  child: ConstrainedBox(
                    key: _cardKey,
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: LiquidGlassLens(
                      style: themedGlassStyle(
                        widget.theme,
                        shape: shape,
                        // Keep the mode's hue but keep it faint (alpha 0.12)
                        // so the page stays visible through the glass.
                        accent: widget.tint.withValues(alpha: .12),
                      ),
                      child: Padding(
                        padding: widget.padding,
                        child: widget.content,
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
