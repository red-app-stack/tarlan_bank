import 'dart:async' show Timer, unawaited;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show Routes, pushedDepth;
import 'package:tarlan_bank/core/widgets/glass_refresh_indicator.dart'
    show GlassRefreshScope;
import 'package:tarlan_bank/features/auth/domain/access_policy.dart'
    show AccessLevel, accessLevel;
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/security/domain/pin_gate.dart'
    show loadingExitFor;
import 'package:tarlan_bank/features/security/providers/pin_gate_provider.dart';

/// Blur (gaussian sigma) applied to the live mesh behind the loading screen.
const double loadingBlurSigma = 18;

/// How strongly the theme surface colour tones the blurred background down.
/// 0 = untouched, 1 = flat surface colour.
const double loadingTintOpacity = 0.5;

/// How long the loading screen may wait before it gives up and goes back.
/// Lower it (or block the auth / gate check) to test the timeout path.
const Duration loadingTimeoutDuration = Duration(seconds: 3);

/// Remembers that the loading screen gave up, so the router's "hold while
/// checks are pending" rule does not bounce the user straight back to it.
/// Plain mutable holder on purpose: it is read inside `redirect` and written
/// from a timer, and must never notify (or be modified during a build).
class LoadingTimeout {
  bool expired = false;
}

final loadingTimeoutProvider = Provider<LoadingTimeout>(
  (ref) => LoadingTimeout(),
);

/// Shown while the auth stream / device-code storage is still resolving.
///
/// It draws nothing of its own. The shell's single mesh background sits behind
/// the navigator, so this page is a scrim over it: a real backdrop blur plus a
/// flat tint. Neither is an opacity animation, and the route uses
/// `loadingPage` (no enter transition), so no background element fades; the
/// blurred, toned-down look is there from the first frame.
///
/// The spinner is the shell's own glass refresh indicator, held for as long
/// as this page is up (see `GlassRefreshController.hold`).
///
/// WHY THIS PAGE DECIDES ITS OWN EXIT: go_router's refresh re-evaluates the
/// last `go()` location (e.g. `/home`), not a pushed page and not this route.
/// A pushed `/loading?target=/profile` was therefore never re-evaluated and
/// stayed up forever. So the page watches auth and the PIN gate itself and
/// navigates as soon as `loadingExitFor` yields a destination, keeping the
/// stack (replace the pushed page, or `go` when it is the base).
class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key, this.target});

  /// Where the user was heading (the `target` query parameter).
  final String? target;

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen> {
  VoidCallback? _release;
  Animation<double>? _routeAnimation;
  Timer? _timeout;
  bool _left = false;

  @override
  void initState() {
    super.initState();
    // AppShell owns the indicator and sits above this page. The hold is
    // applied after the frame, so starting it here is safe.
    _release = GlassRefreshScope.maybeOf(context)?.hold();
    _timeout = Timer(loadingTimeoutDuration, _onTimeout);
    // State may already be resolved by the time we are mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryExit());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (animation == _routeAnimation) return;
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _routeAnimation = animation?..addStatusListener(_onRouteStatus);
  }

  void _onRouteStatus(AnimationStatus status) {
    // The page is being replaced: send the spinner away together with the
    // hand-off instead of leaving it up until this page is unmounted.
    if (status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed) {
      _releaseSpinner();
    }
  }

  void _releaseSpinner() {
    final release = _release;
    _release = null;
    release?.call();
  }

  /// Leaves once, then ignores everything else. Navigation runs in a
  /// microtask because the trigger can fire while the tree is building.
  void _leave(String why, void Function(GoRouter router) navigate) {
    if (_left) return;
    _left = true;
    _timeout?.cancel();
    debugPrint('[Loading] $why');
    Future.microtask(() {
      if (!mounted) return;
      navigate(GoRouter.of(context));
    });
  }

  void _tryExit() {
    if (_left || !mounted) return;
    final exit = loadingExitFor(
      authLevel: accessLevel(ref.read(authStateProvider)),
      gate: ref.read(pinGateProvider).status,
      target: widget.target,
    );
    if (exit == null) return;
    _leave('checks done -> $exit', (router) {
      // Pushed (redirected from a push): replace it so Back still returns to
      // the opener. Base page (cold start): there is nothing under it.
      if (pushedDepth(router) > 0) {
        unawaited(router.pushReplacement(exit));
      } else {
        router.go(exit);
      }
    });
  }

  void _onTimeout() {
    if (_left || !mounted) return;
    final auth = accessLevel(ref.read(authStateProvider));
    final gate = ref.read(pinGateProvider).status;
    debugPrint(
      '[Loading] timed out after ${loadingTimeoutDuration.inSeconds}s '
      '(auth=$auth gate=$gate target=${widget.target})',
    );
    // Stop the router from sending us straight back while still pending.
    ref.read(loadingTimeoutProvider).expired = true;
    _leave('timeout -> back', (router) {
      if (router.canPop()) {
        router.pop();
        return;
      }
      // Cold start: nothing to go back to. While auth itself is unresolved the
      // only screen the router lets through is login; otherwise open home
      // (reachable at guest level while the PIN check is still pending).
      router.go(auth == AccessLevel.loading ? Routes.login : Routes.home);
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _releaseSpinner();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (_, _) => _tryExit());
    ref.listen(pinGateProvider, (_, _) => _tryExit());

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: loadingBlurSigma,
          sigmaY: loadingBlurSigma,
          // clamp: otherwise the blur fades the screen edges to transparent.
          tileMode: TileMode.clamp,
        ),
        child: ColoredBox(
          color: scheme.surface.withValues(alpha: loadingTintOpacity),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
