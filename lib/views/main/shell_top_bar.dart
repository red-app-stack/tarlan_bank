import 'dart:ui';

import 'package:flutter_svg/svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show
        LiquidGlassBatch,
        LiquidGlassBlender,
        LiquidGlassFlex,
        LiquidGlassLens,
        LiquidGlassShape,
        LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/generated/app_localizations.dart';
import 'package:tarlan_bank/utils/themes/glass_settings.dart';
import 'package:tarlan_bank/views/shared/app_icons.dart';

import '../shared/cached_user_avatar.dart';
import '../shared/formatters.dart';
import '../shared/liquid_motion.dart';
import '../../utils/themes/theme_extension.dart' show Extra;

/// Shell top bar: one continuous glass capsule (matching the bottom nav)
/// holding the cached avatar, greeting, search field and notifications button.
/// The search pill and bell keep their own lenses inside the shared batch.
class ShellTopBar extends StatefulWidget implements PreferredSizeWidget {
  const ShellTopBar({
    super.key,
    required this.searchController,
    required this.displayName,
    required this.photoUrl,
    required this.onProfileTap,
    required this.onNotificationsTap,
    this.isLoggedIn = true,
  });

  final TextEditingController searchController;
  final String displayName;
  final String photoUrl;
  final VoidCallback onProfileTap;
  final VoidCallback onNotificationsTap;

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

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_updateSearchState);
    widget.searchController.addListener(_updateSearchState);
  }

  @override
  void dispose() {
    _searchFocus.removeListener(_updateSearchState);
    widget.searchController.removeListener(_updateSearchState);
    _searchFocus.dispose();
    super.dispose();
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

  static const double controlSize = 40;

  /// Layout room around a flexing glass control. The lens stays [controlSize]
  /// so its rest size (and therefore the flex driver) does not change; this
  /// outer box only reserves space for the deformation to grow into.

  Widget _notificationsButton(ThemeData theme, AppLocalizations l) {
    final iconColor = theme.colorScheme.primary;
    final badgeColor = notificationColor(theme);
    return SizedBox(
      width: controlSize + 16,
      height: controlSize,
      child: Center(
        child: SizedBox(
          width: controlSize,
          height: controlSize,
          child: LiquidGlassLens(
            style: themedGlassStyle(
              theme,
              // Half the 40pt control: a full circle.
              shape: const LiquidGlassShape.roundedRectangle(
                cornerRadius: 40 / 2,
              ),
              accent: theme.colorScheme.secondaryContainer,
            ),
            // Soft-body press: the bell squashes under the finger and springs
            // back. The IconButton that used to be here drew its ripple on the
            // Scaffold's Material, underneath this lens, so the glass hid it.
            touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Tooltip(
                  message: l.auNotificationsTitle,
                  child: Semantics(
                    button: true,
                    label: l.auNotificationsTitle,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onNotificationsTap,
                      child: Center(
                        child: SvgPicture.asset(
                          AppIcons.notifications,
                          width: 24,
                          height: 24,
                          colorFilter: ColorFilter.mode(
                            iconColor,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // The accent marks unread notifications, not the bell itself.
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
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final double avatarSize = 40 - 5;

    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        children: [
          // ClipRect keeps the blur inside the status-bar strip; BackdropFilter
          // samples only what is already painted BEHIND this box (the mesh),
          // not the translucent tint painted on top of it.
          ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
              child: ColoredBox(
                color: theme.colorScheme.surface.withValues(alpha: .5),
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).top,
                  width: double.infinity,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: LiquidGlassBatch(
              // One shared glass capsule for the whole bar, matching the
              // bottom nav's continuous-rounded shell. The 16/8 outer plus
              // 12/8 inner padding clear the lens rim; the bell's 56pt cell
              // and these paddings add up to the 88pt preferred height.
              child: LiquidGlassLens(
                style: themedGlassStyle(
                  theme,
                  shape: const LiquidGlassShape.continuousRoundedRectangle(
                    cornerRadius: 40,
                  ),
                ),
                child: Padding(
                  // Room for the blender's neck and the bell's flex growth:
                  // the lens clips its child to its own outline. The 56pt
                  // bell cell supplies the rest of the 88pt bar height.
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: avatarSize,
                        height: avatarSize,
                        child: Tooltip(
                          message: l.auProfileTitle,
                          // Not an InkWell: its ripple is painted on the Material
                          // BEHIND the child, so an opaque photo covers it entirely.
                          child: LiquidPress(
                            semanticLabel: l.auProfileTitle,
                            onTap: widget.onProfileTap,
                            child: widget.isLoggedIn
                                ? CachedUserAvatar(
                                    imageUrl: widget.photoUrl,
                                    initials: _avatarInitials(
                                      widget.displayName,
                                    ),
                                    size: avatarSize,
                                    backgroundColor: theme.colorScheme.primary
                                        .withValues(alpha: 0.12),
                                    foregroundColor: theme.colorScheme.primary,
                                  )
                                : AppIcons.svg(
                                    AppIcons.avatarEmpty,
                                    size: avatarSize,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.topBarGreeting,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                            Text(
                              widget.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Search pill + bell are two lenses in ONE package
                      // LiquidGlassBlender: its metaball pass grows a liquid
                      // bridge between the neighbours. Each keeps its own
                      // corner shape; the group owns the single material.
                      // Excluded from the bar's batch so the fused surface
                      // refracts the bar glass instead of the page copy.
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: LiquidGlassBlender(
                            smoothness: 8,
                            style: themedGlassStyle(
                              theme,
                              shape:
                                  const LiquidGlassShape.continuousRoundedRectangle(
                                    cornerRadius: 40,
                                  ),
                            ),
                            child: Stack(
                              // The blender pads its bounds for the neck and
                              // spring overshoot; let that paint outside the
                              // 40pt row box before the outer lens clips it.
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: Row(
                                    children: [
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
                                      // The bell's cell already reserves 8pt
                                      // on each side for its flex; no extra
                                      // gap or the low smoothness bridge won't
                                      // reach the search pill.
                                      _notificationsButton(theme, l),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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
