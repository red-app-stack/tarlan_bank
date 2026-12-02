import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show
        LiquidGlassBatch,
        LiquidGlassBlender,
        LiquidGlassFlex,
        LiquidGlassLens,
        LiquidGlassShape,
        LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/shell/shell_hero.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show Routes, currentTopLocation;
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/cached_user_avatar.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

// ===========================================================================
// HOW THIS BAR CONNECTS TO OTHER SCREENS
// ===========================================================================
//
// One ShellTopBar instance stays mounted across home -> profile -> home. It
// watches the router itself and morphs between LAYOUTS, so nothing rebuilds
// or flickers. To connect a screen:
//
//  1. Keep the bar on the route: add the path to `topBarRoutes` (routes.dart).
//     Otherwise AppShell unmounts the bar and there is nothing to fly from.
//
//  2. Give the route a layout in [shellTopBarLayouts] below (leading slot:
//     avatar / logout / none, greeting shown or hidden, bell active or not).
//     Unlisted routes use [ShellTopBarLayout.home]. Nested paths inherit the
//     layout of the longest matching parent.
//
//  3. Shared elements: put the SAME tag here and on the destination screen.
//        avatar   -> CachedUserAvatar(heroTag: ShellHeroTags.avatar)
//        greeting -> ShellHeroText(..., tag: ShellHeroTags.greeting)
//        name     -> ShellHeroText(..., tag: ShellHeroTags.name)
//     The destination must be a pushed page. A new tag = add a constant to
//     ShellHeroTags and wrap the element on both ends.
//
// Structure (important):
//   UNDERLAY  = everything glass, inside ONE LiquidGlassBlender: the logout
//               button, the search pill and the bell. They blend together.
//   OVERLAY   = the avatar and greeting, drawn in a Stack on top of the
//               blend. They are not glass, so they never join the blend.
// Both layers reserve identical widths (same slot, same animated _Collapse),
// so the overlay lines up exactly with the space the underlay leaves for it.
//
// Timing: keep [kShellTopBarMorph] equal to the destination route transition
// (200 ms for slide pages in app_router.dart, 420 ms for glassPage).
//
// Hidden elements stay MOUNTED (invisible) so they remain flight partners
// when the screen is popped.
//
// New kind of change (e.g. hide the bell): add a field to
// [ShellTopBarLayout], then wrap that part in _Fade / _Collapse in build.
// ===========================================================================

/// Duration of the top bar's morph between layouts.
const Duration kShellTopBarMorph = Duration(milliseconds: 200);

/// What occupies the leading slot.
enum ShellTopBarLeading { avatar, logout, none }

/// What the bar shows on a route.
@immutable
class ShellTopBarLayout {
  const ShellTopBarLayout({
    this.leading = ShellTopBarLeading.avatar,
    this.greeting = true,
    this.bellActive = true,
    this.visible = true,
  });

  final ShellTopBarLeading leading;

  /// The "Greetings, / Name" block. Collapses so the search pill widens.
  final bool greeting;

  /// Whether the bell reacts to taps.
  final bool bellActive;

  /// The whole capsule fades out (bar stays mounted). Hidden routes keep
  /// their flight partners alive, so hero flights still have an endpoint.
  final bool visible;

  /// Tab roots: avatar + greeting.
  static const home = ShellTopBarLayout();

  /// Profile: avatar and texts flew into the page; the slot becomes a logout
  /// button and the greeting is gone.
  static const profile = ShellTopBarLayout(
    leading: ShellTopBarLeading.logout,
    greeting: false,
    bellActive: false,
  );

  /// PIN gate (/codeEntering): capsule hidden while the bar stays mounted, so
  /// the avatar keeps flying to/from CodeEnteringScreen's own copy. Routes in
  /// authRoutes would unmount the bar entirely and break that flight.
  static const pinGate = ShellTopBarLayout(visible: false);
}

/// Route -> layout. Add new screens here.
const Map<String, ShellTopBarLayout> shellTopBarLayouts = {
  Routes.profile: ShellTopBarLayout.profile,
  // Stays mounted while hidden (visible: false) so the avatar hero partner
  // survives flights to/from the PIN screen; authRoutes would unmount it.
  Routes.codeEntering: ShellTopBarLayout.pinGate,
};

ShellTopBarLayout shellTopBarLayoutFor(String location) {
  final path = Uri.tryParse(location)?.path ?? location;
  final exact = shellTopBarLayouts[path];
  if (exact != null) return exact;
  String? best;
  for (final key in shellTopBarLayouts.keys) {
    if (path.startsWith('$key/') &&
        (best == null || key.length > best.length)) {
      best = key;
    }
  }
  return best == null ? ShellTopBarLayout.home : shellTopBarLayouts[best]!;
}

/// Shell top bar: one continuous glass capsule (matching the bottom nav).
/// Underlay: logout + search pill + bell in one blender. Overlay: avatar and
/// greeting on top, both opening the profile.
class ShellTopBar extends StatefulWidget implements PreferredSizeWidget {
  const ShellTopBar({
    super.key,
    required this.searchController,
    required this.displayName,
    required this.photoUrl,
    required this.onProfileTap,
    required this.onNotificationsTap,
    this.onLogoutTap,
    this.logoutLabel = 'Log out',
    this.isLoggedIn = true,
  });

  final TextEditingController searchController;
  final String displayName;
  final String photoUrl;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;

  /// Used by the logout button on layouts with [ShellTopBarLeading.logout].
  final VoidCallback? onLogoutTap;
  final String logoutLabel;

  /// Signed-out users get the empty-avatar artwork instead of initials.
  final bool isLoggedIn;

  // 40 control + 2*12 lens padding + 2*4 outer padding + 2*8 flex room.
  @override
  Size get preferredSize => const Size.fromHeight(40 + 24 + 8 + 16);

  @override
  State<ShellTopBar> createState() => _ShellTopBarState();
}

class _ShellTopBarState extends State<ShellTopBar> {
  final _searchFocus = FocusNode();
  bool _searchActive = false;

  late final GoRouter _router;
  late ShellTopBarLayout _layout;
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_updateSearchState);
    widget.searchController.addListener(_updateSearchState);
    _router = GoRouter.of(context);
    _layout = _layoutNow();
    _router.routerDelegate.addListener(_onRouteChanged);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRouteChanged);
    _searchFocus.removeListener(_updateSearchState);
    widget.searchController.removeListener(_updateSearchState);
    _searchFocus.dispose();
    super.dispose();
  }

  ShellTopBarLayout _layoutNow() =>
      shellTopBarLayoutFor(currentTopLocation(_router));

  // Same pattern as AppShell: never setState from inside a router notify.
  void _onRouteChanged() {
    if (_syncScheduled || !mounted) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      final next = _layoutNow();
      if (!identical(next, _layout)) setState(() => _layout = next);
    });
  }

  /// The search icon is "active" while the field is focused or has a query.
  void _updateSearchState() {
    final active =
        _searchFocus.hasFocus || widget.searchController.text.isNotEmpty;
    if (active == _searchActive) return;
    setState(() => _searchActive = active);
  }

  String _avatarInitials(String name) {
    final initials = getInitials(name);
    if (initials.isNotEmpty) return initials;
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  Widget _searchField(ThemeData theme, AppLocalizations l) {
    final cs = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: TextField(
            controller: widget.searchController,
            focusNode: _searchFocus,
            textAlignVertical: TextAlignVertical.center,
            textInputAction: TextInputAction.search,
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: true,
              fillColor: Colors.transparent,
              hintText: l.searchHint,
              hintStyle: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            ),
          ),
        ),
        // Zoom (search) icon sits on the right edge of the pill.
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: SvgPicture.asset(
            _searchActive ? AppIcons.searchActive : AppIcons.search,
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(cs.onSurfaceVariant, BlendMode.srcIn),
          ),
        ),
      ],
    );
  }

  /// The 40pt circular glass button shared by the bell and the logout button,
  /// so both look identical. Always built inside the blender.
  Widget _glassCircle(
    ThemeData theme, {
    required Widget icon,
    required String tooltip,
    required VoidCallback? onTap,
    bool badge = false,
  }) {
    final badgeColor = notificationColor(theme);
    return SizedBox(
      width: 40,
      height: 40,
      child: LiquidGlassLens(
        style: themedGlassStyle(
          theme,
          // Half the 40pt control: a full circle.
          shape: const LiquidGlassShape.roundedRectangle(cornerRadius: 40 / 2),
          accent: theme.colorScheme.secondaryContainer,
        ),
        // Soft-body press: squashes under the finger and springs back.
        touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Tooltip(
              message: tooltip,
              child: Semantics(
                button: true,
                label: tooltip,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Center(child: icon),
                ),
              ),
            ),
            // The accent marks unread notifications, not the bell itself.
            if (badge)
              Positioned(
                top: 10,
                right: 10,
                child: IgnorePointer(
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: badgeColor.withValues(alpha: 0.45),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _notificationsButton(
    ThemeData theme,
    AppLocalizations l,
    ShellTopBarLayout layout,
  ) {
    return SizedBox(
      width: 40 + 16,
      height: 40,
      child: Center(
        child: _glassCircle(
          theme,
          tooltip: l.auNotificationsTitle,
          onTap: layout.bellActive ? widget.onNotificationsTap : null,
          badge: true,
          icon: SvgPicture.asset(
            AppIcons.notifications,
            width: 24,
            height: 24,
            colorFilter: ColorFilter.mode(
              theme.colorScheme.primary,
              BlendMode.srcIn,
            ),
          ),
        ),
      ),
    );
  }

  /// Logout lens living in the blender's leading slot. It scales in/out; at
  /// scale 0 it is not built at all, so it never joins the blend.
  Widget _logoutSlot(ThemeData theme, bool visible) {
    return SizedBox(
      width: 48,
      height: 40,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: visible ? 1 : 0),
        duration: kShellTopBarMorph,
        curve: Curves.easeInOutCubic,
        builder: (_, v, _) => v < 0.01
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerLeft,
                child: Transform.scale(
                  scale: v,
                  child: _glassCircle(
                    theme,
                    tooltip: widget.logoutLabel,
                    onTap: widget.onLogoutTap,
                    icon: Icon(
                      Icons.logout_rounded,
                      size: 24,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _avatar(ThemeData theme, AppLocalizations l, double avatarSize) {
    return Tooltip(
      message: l.auProfileTitle,
      child: LiquidPress(
        semanticLabel: l.auProfileTitle,
        onTap: widget.onProfileTap,
        child: widget.isLoggedIn
            ? CachedUserAvatar(
                imageUrl: widget.photoUrl,
                initials: _avatarInitials(widget.displayName),
                size: avatarSize,
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.12,
                ),
                foregroundColor: theme.colorScheme.primary,
                // Flies to the profile avatar (and back).
                heroTag: ShellHeroTags.avatar,
              )
            : AppIcons.svg(AppIcons.avatarEmpty, size: avatarSize),
      ),
    );
  }

  /// Greeting with shared-element texts. [hero] false builds the same block
  /// with plain Texts: used as an invisible width spacer in the underlay so
  /// the heroes exist only once (in the overlay).
  Widget _greeting(ThemeData theme, AppLocalizations l) {
    final style = theme.textTheme.bodyMedium;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShellHeroText(
          l.topBarGreeting,
          tag: ShellHeroTags.greeting,
          style: style?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          maxLines: 1,
        ),
        ShellHeroText(
          widget.displayName,
          tag: ShellHeroTags.name,
          style: style,
          maxLines: 1,
        ),
      ],
    );
  }

  /// Glass layer: logout + search pill + bell in ONE blender.
  Widget _underlay(
    ThemeData theme,
    AppLocalizations l,
    ShellTopBarLayout layout,
  ) {
    return SizedBox(
      height: 56,
      child: LiquidGlassBlender(
        smoothness: 8,
        style: themedGlassStyle(
          theme,
          shape: const LiquidGlassShape.continuousRoundedRectangle(
            cornerRadius: 40,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Row(
                children: [
                  // Space for the avatar (overlay) or the logout lens.
                  _logoutSlot(
                    theme,
                    layout.leading == ShellTopBarLeading.logout,
                  ),
                  // Invisible twin of the overlay greeting: same width, same
                  // animation, so the search pill starts where it should.
                  _Collapse(
                    visible: layout.greeting,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Opacity(opacity: 0, child: _greeting(theme, l)),
                        const SizedBox(width: 16),
                      ],
                    ),
                  ),
                  Expanded(
                    child: LiquidGlassLens(
                      style: themedGlassStyle(
                        theme,
                        shape:
                            const LiquidGlassShape.continuousRoundedRectangle(
                              cornerRadius: 40,
                            ),
                      ),
                      child: SizedBox(
                        height: 40,
                        child: _searchField(theme, l),
                      ),
                    ),
                  ),
                  // The bell's cell already reserves 8pt on each side for
                  // its flex; no extra gap or the low smoothness bridge
                  // won't reach the search pill.
                  _notificationsButton(theme, l, layout),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Non-glass layer drawn over the blend: avatar and greeting, both opening
  /// the profile.
  Widget _overlay(
    ThemeData theme,
    AppLocalizations l,
    ShellTopBarLayout layout,
    double avatarSize,
  ) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: _Fade(
                    visible: layout.leading == ShellTopBarLeading.avatar,
                    child: _avatar(theme, l, avatarSize),
                  ),
                ),
              ),
            ),
          ),
          _Collapse(
            visible: layout.greeting,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onProfileTap,
                  child: Semantics(
                    button: true,
                    label: l.auProfileTitle,
                    child: _greeting(theme, l),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final layout = _layout;
    final double avatarSize = 40 - 5;

    // "Hidden" means invisible, not unmounted: the bar keeps its layout and
    // flight partners on routes like /codeEntering. Instant swap — animated
    // opacity interferes with liquid glass blending (see pinGate).
    return IgnorePointer(
      ignoring: !layout.visible,
      child: Opacity(
        opacity: layout.visible ? 1 : 0,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: LiquidGlassBatch(
              child: LiquidGlassLens(
                style: themedGlassStyle(
                  theme,
                  shape: const LiquidGlassShape.continuousRoundedRectangle(
                    cornerRadius: 40,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _underlay(theme, l, layout),
                      Positioned.fill(
                        child: _overlay(theme, l, layout, avatarSize),
                      ),
                    ],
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

/// Fades [child] in/out in place. The child stays mounted and keeps its size;
/// taps are blocked while it is mostly invisible.
class _Fade extends StatelessWidget {
  const _Fade({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: visible ? 1 : 0),
      duration: kShellTopBarMorph,
      curve: Curves.easeInOutCubic,
      child: child,
      builder: (_, v, child) => IgnorePointer(
        ignoring: v < 0.5,
        child: Opacity(opacity: v, child: child),
      ),
    );
  }
}

/// Fades and collapses [child] horizontally (width -> 0). The child stays
/// mounted and left-anchored, so shared-element flights can still measure it
/// while hidden. Used with identical params in both layers so they stay in
/// sync.
class _Collapse extends StatelessWidget {
  const _Collapse({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: visible ? 1 : 0),
      duration: kShellTopBarMorph,
      curve: Curves.easeInOutCubic,
      child: child,
      builder: (_, v, child) => ExcludeSemantics(
        excluding: v < 0.01,
        child: IgnorePointer(
          ignoring: v < 0.5,
          child: ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: Opacity(opacity: v, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
