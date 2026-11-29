import 'package:flutter_svg/svg.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show
        LiquidGlassBatch,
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

/// Split shell top bar: cached avatar, greeting, a glass search pill and a
/// circular glass notifications button. The bars no longer share one surface.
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

  @override
  Size get preferredSize => const Size.fromHeight(40 + 16 * 2);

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

  Widget _notificationsButton(ThemeData theme, AppLocalizations l) {
    final iconColor = theme.colorScheme.primary;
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
                      colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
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
          ColoredBox(
            color: theme.colorScheme.surface.withValues(alpha: .0),
            child: SizedBox(
              height: MediaQuery.paddingOf(context).top,
              width: double.infinity,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            child: LiquidGlassBatch(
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
                                initials: _avatarInitials(widget.displayName),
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
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: LiquidGlassLens(
                        style: themedGlassStyle(
                          theme,
                          shape:
                              const LiquidGlassShape.continuousRoundedRectangle(
                                cornerRadius: 40,
                              ),
                        ),
                        child: _searchField(theme, l),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _notificationsButton(theme, l),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
