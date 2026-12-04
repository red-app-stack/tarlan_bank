import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show Routes, shellOverlayMarker;
import 'package:tarlan_bank/core/router/shell_index_provider.dart';
import 'package:tarlan_bank/core/router/system_back.dart';
import 'package:tarlan_bank/core/widgets/exit_app_dialog.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/security/providers/pin_gate_provider.dart';

/// Host for the three tab branches (StatefulShellRoute). It draws NO
/// background or bars: the root [AppShell] owns those. This widget only keeps
/// tab behaviour: pending tab/overlay requests, the profile-completeness
/// check, system Back and syncing the selected tab into [shellIndexProvider].
///
/// Order of tabs MUST match StatefulShellBranch order in app_router.dart.
class MainShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _tabPaths = [Routes.home, Routes.qr, Routes.menu];

  late final GoRouter _router;
  late final ShellBranchHandle _branchHandle;
  bool _routeUpdateScheduled = false;

  @override
  void initState() {
    super.initState();
    _router = GoRouter.of(context);
    _branchHandle = ref.read(shellBranchHandleProvider)
      ..shell = widget.navigationShell;
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncShellIndex());
    _router.routerDelegate.addListener(_onRouteChanged);
    ref.listenManual<int>(shellIndexProvider, (prev, next) {
      if (prev == next) return;
      if (next != widget.navigationShell.currentIndex) {
        widget.navigationShell.goBranch(next);
      }
    });
    // Also react to requests made while the shell is already mounted (PIN
    // entered inside a branch): initState alone would leave them stale.
    ref.listenManual<String?>(
      pendingShellTabProvider,
      (_, next) => _consumePendingTab(next),
    );
    _consumePendingTab(ref.read(pendingShellTabProvider));
    final overlay = ref.read(pendingOverlayRouteProvider);
    if (overlay != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.push(overlay, extra: const {shellOverlayMarker: true});
        ref.read(pendingOverlayRouteProvider.notifier).clear();
      });
    }
    // Existing accounts can be missing fields after an app update. Check
    // once per shell lifetime (cold start, or returning from login) so they
    // cannot use the app with an incomplete profile.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final user = ref.read(currentUserProvider);
      if (user == null || user.isAnonymous) return;
      bool complete;
      try {
        complete = await ref
            .read(authRepositoryProvider)
            .isProfileComplete(user.uid);
      } catch (_) {
        return; // offline / rules hiccup: never lock the user out. Maybe add logout if severe.
      }
      if (!mounted || complete || !ref.read(isFullUserProvider)) return;
      final location = GoRouterState.of(context).uri.toString();
      if (location.startsWith(Routes.completeProfile)) return;
      context.go(
        Uri(
          path: Routes.completeProfile,
          queryParameters: {'target': location},
        ).toString(),
      );
    });
  }

  void _consumePendingTab(String? tab) {
    if (tab == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final index = _tabPaths.indexOf(tab);
      if (index >= 0) {
        final alreadyInBranch = widget.navigationShell.currentIndex == index;
        final currentPath = GoRouterState.of(context).uri.path;
        final alreadyOnRequestedTab =
            currentPath == tab || currentPath.startsWith('$tab/');
        final resetToInitial = alreadyInBranch && alreadyOnRequestedTab;
        widget.navigationShell.goBranch(index, initialLocation: resetToInitial);
        ref.read(shellIndexProvider.notifier).setIndex(index);
      }
      ref.read(pendingShellTabProvider.notifier).clear();
    });
  }

  @override
  void didUpdateWidget(MainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _branchHandle.shell = widget.navigationShell;
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncShellIndex());
  }

  void _syncShellIndex() {
    if (!mounted) return;
    final selected = widget.navigationShell.currentIndex;
    if (ref.read(shellIndexProvider) != selected) {
      ref.read(shellIndexProvider.notifier).setIndex(selected);
    }
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRouteChanged);
    if (_branchHandle.shell == widget.navigationShell) {
      _branchHandle.shell = null;
    }
    super.dispose();
  }

  void _onRouteChanged() {
    if (_routeUpdateScheduled || !mounted) return;
    _routeUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _routeUpdateScheduled = false;
      _syncShellIndex();
    });
  }

  /// System Back at the shell root: pop a pushed screen first, otherwise
  /// return to the main tab, and only ask to leave when already on main.
  Future<void> _handleSystemBack() async {
    switch (resolveSystemBack(
      canPop: _router.canPop(),
      currentIndex: widget.navigationShell.currentIndex,
    )) {
      case SystemBackAction.pop:
        _router.pop();
      case SystemBackAction.goMain:
        widget.navigationShell.goBranch(0);
        ref.read(shellIndexProvider.notifier).setIndex(0);
      case SystemBackAction.askExit:
        final confirmed = await showExitAppDialog(context);
        if (confirmed == true && mounted) {
          // The app cannot close itself on every platform. Lock the session
          // instead: Firebase stays signed in, but the PIN gate re-challenges.
          ref.read(pinGateProvider.notifier).relock();
          SystemNavigator.pop();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleSystemBack();
      },
      child: widget.navigationShell,
    );
  }
}
