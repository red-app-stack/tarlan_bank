import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/router/app_navigation.dart'
    show rootNavigatorKey;
import 'package:tarlan_bank/utils/themes/glass_settings.dart';
import 'package:tarlan_bank/views/shared/liquid_motion.dart';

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
      backgroundColor: cs?.surfaceContainerHighest,
      foregroundColor: cs?.onSurfaceVariant,
      icon: Icons.info_outline_rounded,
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
      backgroundColor: cs?.tertiaryContainer,
      foregroundColor: cs?.onTertiaryContainer,
      icon: Icons.check_circle_outline_rounded,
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
    final cs = ctx == null ? null : Theme.of(ctx).colorScheme;
    _show(
      ctx,
      message,
      title: title,
      backgroundColor: cs?.errorContainer,
      foregroundColor: cs?.onErrorContainer,
      icon: Icons.warning_amber_rounded,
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
      icon: Icons.error_outline_rounded,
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

  /// Fully custom glass: tint, foreground, icon, title and action are yours.
  static void custom({
    BuildContext? context,
    required String message,
    String? title,
    Color? backgroundColor,
    Color? foregroundColor,
    Color? titleColor,
    IconData? icon,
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
      icon: icon,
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
    IconData? icon,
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
      icon: icon,
      backgroundColor: backgroundColor,
      textColor: foregroundColor,
      titleColor: titleColor,
      actionLabel: actionLabel,
      onActionPressed: onAction,
      fromTop: fromTop,
      endPositionOffset: endPositionOffset,
      duration: duration ?? const Duration(seconds: 4),
      animationDuration: animationDuration ?? const Duration(milliseconds: 400),
      margin: margin,
      padding: padding,
    );
  }
}

void showAppSnackBar(
  BuildContext context, {
  required String message,
  String? title,
  IconData? icon,
  Duration duration = const Duration(seconds: 4),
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
      if (icon != null) Icon(icon, color: foreground, size: 20),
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

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _GlassSnackBar(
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
      onDismissed: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

class _GlassSnackBar extends StatefulWidget {
  const _GlassSnackBar({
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    duration: widget.animationDuration,
    vsync: this,
  );
  late final Animation<Offset> _slide;
  Timer? _timer;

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
    _timer = Timer(widget.displayDuration, _dismiss);
  }

  void _dismiss() {
    _timer?.cancel();
    _controller.reverse().then((_) => widget.onDismissed());
  }

  @override
  void dispose() {
    _timer?.cancel();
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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: LiquidGlassLens(
                style: themedGlassStyle(
                  widget.theme,
                  shape: shape,
                  // Keep the mode's hue but leave the material transparent so
                  // the page stays visible through the glass.
                  accent: widget.tint.withValues(alpha: .18),
                ),
                child: Padding(padding: widget.padding, child: widget.content),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
