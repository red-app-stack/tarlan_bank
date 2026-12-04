import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/providers/service_providers.dart';
import 'package:tarlan_bank/app/shell/shell_top_bar.dart';
import 'package:tarlan_bank/core/router/auth_intent.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show
        Routes,
        ShellChrome,
        shellChromeFor,
        shellOverlayMarker,
        currentTopLocation,
        pushedDepth;
import 'package:tarlan_bank/core/router/shell_index_provider.dart';
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/glass_refresh_indicator.dart'
    show GlassRefreshController, GlassRefreshIndicator;
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';
import 'package:tarlan_bank/core/widgets/mesh_background.dart';
import 'package:tarlan_bank/core/widgets/mesh_seed.dart';
import 'package:tarlan_bank/core/widgets/screen_padding.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/exchange/providers/exchange_providers.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

class _Tab {
  final String path;
  final String icon;
  final String activeIcon;
  final String Function(AppLocalizations) label;
  final bool requiresAuth;

  const _Tab({
    required this.path,
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.requiresAuth = false,
  });
}

/// Order MUST match StatefulShellBranch order in app_router.dart.
/// (Index 0..2 = home, qr, menu.)
const _tabs = [
  _Tab(
    path: Routes.home,
    icon: AppIcons.home,
    activeIcon: AppIcons.homeActive,
    label: lHome,
  ),
  _Tab(
    path: Routes.qr,
    icon: AppIcons.qr,
    activeIcon: AppIcons.qrActive,
    label: lQr,
    requiresAuth: true,
  ),
  _Tab(
    path: Routes.menu,
    icon: AppIcons.menu,
    activeIcon: AppIcons.menuActive,
    label: lServices,
  ),
];

/// Full-capsule outline of the 64pt bottom bar.
const LiquidGlassShape _navBarShape =
    LiquidGlassShape.continuousRoundedRectangle(cornerRadius: 64);

/// The sliding selection capsule sits 6pt inside the bar.
const LiquidGlassShape _navCapsuleShape =
    LiquidGlassShape.continuousRoundedRectangle(cornerRadius: 26);

/// Where the mesh background sits per route: absolute positions for pages
/// left of home, relative offsets for overlays opened from any tab.
const _meshPlaces = MeshPlaces(
  rules: {
    // absolute: further LEFT than home (index 0)
    '/profile': MeshPlaceRule(x: -1, depth: 1),
    // relative: ONE RIGHT of whichever tab it was opened from
    '/notifications': MeshPlaceRule(x: 1, relative: true, depth: 1),
    Routes.codeEntering: MeshPlaceRule(x: 1, relative: true, depth: 4),
  },
);

String lQr(AppLocalizations l) => l.bankQr;
String lHome(AppLocalizations l) => l.home;
String lServices(AppLocalizations l) => l.navServices;

String _tabIcon(int index, bool selected) =>
    selected ? _tabs[index].activeIcon : _tabs[index].icon;

/// Root app shell: the ONE owner of the mesh background plus the optional
/// top bar and bottom nav. Every routed page (tabs, detail screens, auth)
/// renders as [child] inside it, so the background is never rebuilt or
/// duplicated. What surrounds a page is decided per route by
/// [shellChromeFor] in routes.dart.
class AppShell extends ConsumerStatefulWidget {
  final Widget child;

  const AppShell({super.key, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _searchController = TextEditingController();

  /// Manual handle on the shell's refresh indicator. Screens below reach it
  /// through `GlassRefreshScope.maybeOf(context)` (the loading screen holds the
  /// spinner with it), so there is no GlobalKey to thread through the router.
  final _refreshController = GlassRefreshController();
  late final GoRouter _router;
  String _currentLocation = Routes.home;
  int _pushed = 0;
  bool _routeUpdateScheduled = false;

  @override
  void initState() {
    super.initState();
    _router = GoRouter.of(context);
    _currentLocation = currentTopLocation(_router);
    _pushed = pushedDepth(_router);
    _router.routerDelegate.addListener(_onRouteChanged);
    if (seed == 0) {
      seed = math.Random().nextInt(1000);
      seedSeen = false;
    }
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRouteChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _pushOverlay(String route) {
    if (!ref.read(isFullUserProvider)) {
      final origin = currentTopLocation(_router);
      ref
          .read(pendingAuthIntentProvider.notifier)
          .request(AuthIntent(target: route, origin: origin));
    }
    context.push(route, extra: const {shellOverlayMarker: true});
  }

  void _onRouteChanged() {
    if (_routeUpdateScheduled || !mounted) return;
    _routeUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _routeUpdateScheduled = false;
      if (!mounted) return;
      final latest = currentTopLocation(_router);
      final pushed = pushedDepth(_router);
      if (latest == _currentLocation && pushed == _pushed) return;
      setState(() {
        _currentLocation = latest;
        _pushed = pushed;
      });
    });
  }

  void _onTap(int index, bool isFullUser) {
    final tab = _tabs[index];
    if (tab.requiresAuth && !isFullUser) {
      final origin = currentTopLocation(_router);
      ref
          .read(pendingAuthIntentProvider.notifier)
          .request(AuthIntent(target: tab.path, origin: origin));
      context.push(Routes.login);
      return;
    }
    final branches = ref.read(shellBranchHandleProvider).shell;
    if (branches == null) {
      _router.go(tab.path);
    } else if (index == branches.currentIndex) {
      branches.goBranch(index, initialLocation: true);
    } else {
      branches.goBranch(index);
    }
    ref.read(shellIndexProvider.notifier).setIndex(index);
  }

  int seed = 0;
  bool seedSeen = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final isFullUser = ref.watch(isFullUserProvider);
    final profile = ref.watch(userProfileProvider).value;
    final authUser = ref.watch(currentUserProvider);
    final displayName = formatGreetingName(
      profile?.fullName ?? authUser?.email ?? l.unknown,
    );
    final selected = ref.watch(shellIndexProvider).clamp(0, _tabs.length - 1);
    final ShellChrome chrome = shellChromeFor(_currentLocation);
    final seedState = ref.watch(meshSeedProvider);

    if (!seedSeen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AppSnackBar.info('Сид фона: $seed');
        seedSeen = true;
      });
    }
    return MeshBackground(
      seed: seedState.seed,
      pageKey: _currentLocation,
      place: _meshPlaces.resolve(
        location: _currentLocation,
        tabIndex: selected,
        pushed: _pushed,
      ),
      layout: MeshLayout.random(seedState.seed).withLoweredY(0.5),
      parallaxStrength: 3, // 0 off, 1 default
      layerStyles: const [
        // far, mid, near
        MeshLayerStyle(
          parallax: .27,
          maxShift: .15,
          lag: .75,
          sway: .15,
          swayMax: .20,
          depthZoom: .125,
        ),
        MeshLayerStyle(
          parallax: .46,
          maxShift: .32,
          lag: .58,
          zoom: .15,
          sway: .21,
          swayMax: .44,
          depthZoom: .36,
        ),
        MeshLayerStyle(
          parallax: .80,
          maxShift: .62,
          lag: .24,
          zoom: .30,
          sway: .40,
          swayMax: .82,
          depthZoom: .51,
        ),
      ],

      child: GlassRefreshIndicator(
        controller: _refreshController,
        duration: 1,
        notificationPredicate: (notification) =>
            notification.depth >= 0 &&
            chrome.topBar &&
            notification.metrics.axis == Axis.vertical,
        onRefresh: () async {
          final newSeed = ref.read(meshSeedProvider.notifier).regenerate();
          await ref.read(exchangeRatesProvider.notifier).refresh();
          if (!mounted) return;
          AppSnackBar.info('Сид фона: $newSeed');
          debugPrint('Сид фона: $newSeed');
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          extendBodyBehindAppBar: true,
          resizeToAvoidBottomInset: false,
          appBar: chrome.topBar
              ? ShellTopBar(
                  searchController: _searchController,
                  displayName: displayName,
                  photoUrl: profile?.photoUrl ?? '',
                  isLoggedIn: isFullUser,
                  onProfileTap: () => _pushOverlay(Routes.profile),
                  // The profile screen owns the notification settings section.
                  onNotificationsTap: () => _pushOverlay(Routes.profile),
                  onLogoutTap: () {
                    ref.read(authRepositoryProvider).logout();
                    ref.read(userRepositoryProvider).clearAll();
                  },
                  logoutLabel: l.logout,
                )
              : null,
          // Pages keep their own Scaffolds; make those see-through so the single
          // shell background shows on every route without per-screen changes.
          body: Theme(
            data: theme.copyWith(scaffoldBackgroundColor: Colors.transparent),
            child: SafeArea(
              top: false,
              bottom: false,
              child: SizedBox.expand(child: widget.child),
            ),
          ),
          bottomNavigationBar: chrome.bottomNav
              ? SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: screenSideMargin / 2,
                        ),
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width,
                          child: _buildGlassSelectionNav(
                            this,
                            theme,
                            l,
                            isFullUser,
                            selected,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

Widget _plainNavItem(
  _AppShellState shell,
  int index,
  int selected,
  ThemeData theme,
  AppLocalizations l,
  bool isFullUser,
) {
  final isSelected = index == selected;
  // No InkWell here: its ripple is painted on a Material and cannot follow the
  // sliding capsule, and the old 26pt radius never matched the 64pt cell. The
  // capsule is the selection feedback; the press itself is LiquidPress.
  return Tooltip(
    message: _tabs[index].label(l),
    child: LiquidPress(
      semanticLabel: _tabs[index].label(l),
      onTap: () => shell._onTap(index, isFullUser),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 2,
        children: [
          SvgPicture.asset(
            _tabIcon(index, isSelected),
            width: 22,
            height: 22,
            colorFilter: ColorFilter.mode(
              theme.colorScheme.onPrimaryContainer,
              BlendMode.srcIn,
            ),
          ),
          Text(
            _tabs[index].label(l),
            style: theme.textTheme.labelMedium?.copyWith(height: 1),
          ),
        ],
      ),
    ),
  );
}

Widget _buildGlassSelectionNav(
  _AppShellState shell,
  ThemeData theme,
  AppLocalizations l,
  bool isFullUser,
  int selected,
) {
  return LiquidSelectionBar(
    selected: selected,
    count: _tabs.length,
    height: 64,
    inset: 6,
    barStyle: themedGlassStyle(theme, shape: _navBarShape),
    // Bar under it is already frosted; use the gentle, tunable capsule
    // refraction constants so labels are not distorted.
    capsuleStyle: themedGlassStyle(
      theme,
      shape: _navCapsuleShape,
      accent: theme.colorScheme.primaryContainer,
      blur: 0,
      refractionIndex: capsuleGlassRefractionIndex,
      refractionWidth: capsuleGlassRefractionWidth,
    ),
    // A large surface: the barely-there flavour of the soft-body response.
    touch: const LiquidGlassTouch.flexing(LiquidGlassFlex.subtle()),
    itemBuilder: (context, index) =>
        _plainNavItem(shell, index, selected, theme, l, isFullUser),
  );
}

/// Glass bar + sliding capsule. The two lenses are siblings inside an
/// unclipped Stack: a glass lens clips its children, so a capsule nested in
/// the bar glass disappears at the edge tabs. `Curves.easeOutBack` overshoot
/// is allowed to hover into the shell's 32px side margins.
class GlassSelectionBar extends StatelessWidget {
  const GlassSelectionBar({
    super.key,
    required this.selected,
    required this.itemCount,
    required this.theme,
    required this.itemBuilder,
  });

  final int selected;
  final int itemCount;
  final ThemeData theme;
  final Widget Function(int index) itemBuilder;

  static const double barHeight = 64;
  static const double inset = 6;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth / itemCount;
        return SizedBox(
          width: double.infinity,
          height: barHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Positioned.fill(
                child: LiquidGlassLens(
                  style: themedGlassStyle(theme, shape: _navBarShape),
                  child: const SizedBox.expand(),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 340),
                curve: Curves.easeOutBack,
                left: selected * itemWidth + inset,
                top: inset,
                bottom: inset,
                width: itemWidth - inset * 2,
                child: LiquidGlassLens(
                  // Tint plus gentle, tunable refraction of the bar below.
                  style: themedGlassStyle(
                    theme,
                    shape: _navCapsuleShape,
                    accent: theme.colorScheme.primaryContainer,
                    blur: 0,
                    refractionIndex: capsuleGlassRefractionIndex,
                    refractionWidth: capsuleGlassRefractionWidth,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              Row(
                children: List.generate(
                  itemCount,
                  (index) => SizedBox(
                    width: itemWidth,
                    height: barHeight,
                    child: itemBuilder(index),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
