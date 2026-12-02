import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' show LiquidGlassBatch;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/shell/shell_hero.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/theme/theme_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/utils/phone_number.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/cached_user_avatar.dart';
import 'package:tarlan_bank/core/widgets/glass_card.dart';
import 'package:tarlan_bank/core/widgets/glass_icon_button.dart';
import 'package:tarlan_bank/core/widgets/screen_padding.dart';
import 'package:tarlan_bank/core/widgets/section_header.dart';
import 'package:tarlan_bank/features/auth/presentation/widgets/profile_picture_avatar.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/auth/providers/profile_picture_provider.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Profile overview from `users/{uid}`: avatar, read-only personal data (phone
/// and email open their change screens) and quick options.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Future<void> _removePhoto(String oldUrl) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(profilePictureServiceProvider).remove(previousUrl: oldUrl);
      await evictProfilePictureCache(oldUrl);
      if (!mounted) return;
      ref.invalidate(userProfileProvider);
      showAppSnackBar(context, message: l.profilePictureRemoved);
    } on AppFailure catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, message: e.message, title: l.error);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, message: l.profilePictureFailed, title: l.error);
    }
  }

  // ── Sections ─────────────────────────────────────────────────────────────

  Widget _dataSection({
    required AppLocalizations l,
    required String iin,
    required String phone,
    required String email,
  }) {
    return _Section(
      title: l.profileDataTitle,
      child: Column(
        spacing: 12,
        children: [
          _DataTile(label: l.profileIinLabel, value: iin),
          _DataTile(
            label: l.profilePhoneLabel,
            value: phone,
            editTooltip: l.phone,
            onEdit: () => context.go(Routes.menuChangePhone),
          ),
          _DataTile(
            label: l.profileEmailLabel,
            value: email,
            editTooltip: l.email,
            onEdit: () => context.go(Routes.menuChangeEmail),
          ),
        ],
      ),
    );
  }

  Widget _optionsSection(AppLocalizations l, ThemeMode themeMode) {
    return _Section(
      title: l.profileOptionsTitle,
      child: _OptionsRow(
        options: [
          _Option(
            icon: AppIcons.language,
            title: l.profileLanguageLabel,
            subtitle: l.currentLanguageName,
            onTap: () => context.go(Routes.menuLanguage),
          ),
          _Option(
            icon: AppIcons.palette,
            title: l.profileAppearanceLabel,
            subtitle: _themeLabel(l, themeMode),
            onTap: () => context.go(Routes.menuAppearance),
          ),
          _Option(
            icon: AppIcons.settings,
            title: l.auSettingsTitle,
            subtitle: l.securitySettings,
            onTap: () => context.go(Routes.menuSecurity),
          ),
        ],
      ),
    );
  }

  String _themeLabel(AppLocalizations l, ThemeMode mode) => switch (mode) {
    ThemeMode.system => l.auThemeSystem,
    ThemeMode.light => l.auThemeLight,
    ThemeMode.dark => l.auThemeDark,
  };

  // ── Avatar ───────────────────────────────────────────────────────────────

  /// Avatar + greeting + name. No title. The three pieces are shared elements
  /// of the shell top bar (see ShellHeroTags): they fly here when the profile
  /// opens and back when it closes.
  Widget _avatarSection({
    required AppLocalizations l,
    required ThemeData theme,
    required String fullName,
    required String photoUrl,
    required double avatarSize,
  }) {
    final cs = theme.colorScheme;
    // "John Doe Smith" -> one word per line, as displayed under the greeting.
    final nameLines = fullName.trim().split(RegExp(r'\s+')).join('\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 16,
          children: [
            ShellHero(
              tag: ShellHeroTags.avatar,
              child: CachedUserAvatar(
                imageUrl: photoUrl,
                initials: getInitials(fullName),
                size: avatarSize,
                backgroundColor: cs.primary.withValues(alpha: 0.1),
                foregroundColor: cs.primary,
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShellHeroText(
                    l.topBarGreeting,
                    tag: ShellHeroTags.greeting,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  ShellHeroText(
                    nameLines,
                    tag: ShellHeroTags.name,
                    style: theme.textTheme.displaySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        // if (photoUrl.isNotEmpty)
        //   TextButton.icon(
        //     onPressed: () => _removePhoto(photoUrl),
        //     icon: AppIcons.svg(AppIcons.clear, size: 16, color: cs.error),
        //     label: Text(
        //       l.profilePictureRemove,
        //       style: TextStyle(color: cs.error),
        //     ),
        //   ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final l = AppLocalizations.of(context);
    final profile = ref.watch(userProfileProvider).value;
    final authUser = ref.watch(currentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final fullName = profile?.fullName ?? authUser?.email ?? l.unknown;
    final photoUrl = profile?.photoUrl ?? '';

    // 150 at a 412 wide screen, scaled proportionally on other widths.
    final avatarSize = 150 * media.size.width / 412;

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: SafeArea(
        bottom: false,
        top: false,
        child: RefreshIndicator(
          edgeOffset: media.padding.top,
          onRefresh: () async => ref.invalidate(userProfileProvider),
          // One batch for the page: every glass card shares a single read of
          // the backdrop. The cards sit side by side and never overlap.
          child: LiquidGlassBatch(
            // Android's stretch overscroll renders the scrollable into its own
            // texture, which turns a lens inside it black at the scroll edges.
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context)
                  .copyWith(overscroll: false),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                // 32 horizontal; clear the floating header on top and the
                // shell bottom nav at the bottom.
                padding: EdgeInsets.fromLTRB(
                  32,
                  shellTopBarExtraTop,
                  32,
                  bottomNavClearance + media.viewPadding.bottom + 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 32,
                  children: [
                    _avatarSection(
                      l: l,
                      theme: theme,
                      fullName: fullName,
                      photoUrl: photoUrl,
                      avatarSize: avatarSize,
                    ),
                    _dataSection(
                      l: l,
                      iin: _orDash(profile?.iin),
                      phone: _orDash(
                        formatDisplayPhone(profile?.phoneNumber ?? ''),
                      ),
                      email: _orDash(profile?.email ?? authUser?.email),
                    ),
                    _optionsSection(l, themeMode),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _orDash(String? value) =>
      value == null || value.isEmpty ? '—' : value;
}

// ── Widgets ────────────────────────────────────────────────────────────────

/// A titled block: [SectionHeader] above its content.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SectionHeader(title: title),
        child,
      ],
    );
  }
}

/// A read-only value in a glass pill: small label above the value. With
/// [onEdit] it becomes a link (`secondaryContainer`) with an edit button on the
/// right; without it, plain data (`primaryContainer`).
class _DataTile extends StatelessWidget {
  const _DataTile({
    required this.label,
    required this.value,
    this.onEdit,
    this.editTooltip,
  });

  final String label;
  final String value;
  final VoidCallback? onEdit;
  final String? editTooltip;

  static const double _minHeight = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onEdit = this.onEdit;

    return GlassCard(
      cornerRadius: 50,
      accent: onEdit == null ? cs.primaryContainer : cs.secondaryContainer,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            spacing: 16,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      value,
                      style: theme.textTheme.labelMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                GlassIconButton(
                  iconPath: AppIcons.edit,
                  tooltip: editTooltip,
                  onTap: onEdit,
                  showBackground: false,
                  iconColor: cs.onSecondaryContainer,
                  size: 40,
                  iconSize: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option {
  const _Option({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

/// Equal-width option tiles that all take the height of the tallest one.
///
/// A glass lens contains a `LayoutBuilder`, so `IntrinsicHeight` cannot size
/// it (same constraint as `GlassPillButton`). Instead the texts are measured
/// with [TextPainter] at the real tile width and text scale, and that height
/// is handed to every tile.
class _OptionsRow extends StatelessWidget {
  const _OptionsRow({required this.options});

  final List<_Option> options;

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final titleStyle = textTheme.labelMedium;
    final subtitleStyle = textTheme.labelSmall;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;

    double measure(String text, TextStyle? style, double width, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: lines,
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: width);
      return painter.height;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth =
            (constraints.maxWidth - _gap * (options.length - 1)) /
            options.length;
        final textWidth = tileWidth - 2 * _OptionTile.padding;

        var height = 0.0;
        for (final option in options) {
          height = math.max(
            height,
            _OptionTile.heightFor(
              titleHeight: measure(option.title, titleStyle, textWidth, 1),
              subtitleHeight: measure(
                option.subtitle,
                subtitleStyle,
                textWidth,
                2,
              ),
            ),
          );
        }

        return SizedBox(
          height: height.ceilToDouble() + 1,
          child: Row(
            spacing: _gap,
            children: [
              for (final option in options)
                Expanded(child: _OptionTile(option: option)),
            ],
          ),
        );
      },
    );
  }
}

/// A `secondaryContainer` glass tile that opens its route: icon on top, title
/// and subtitle below.
class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.option});

  final _Option option;

  static const double padding = 8;
  static const double _iconSize = 40;
  static const double _iconGap = 12;
  static const double _textGap = 4;

  /// Tile height for the measured text heights.
  static double heightFor({
    required double titleHeight,
    required double subtitleHeight,
  }) =>
      2 * padding +
      _iconSize +
      _iconGap +
      titleHeight +
      _textGap +
      subtitleHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return GlassCard(
      accent: cs.secondaryContainer,
      cornerRadius: 16,
      semanticLabel: option.title,
      onTap: option.onTap,
      child: Padding(
        padding: const EdgeInsets.all(padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIcons.svg(
              option.icon,
              size: _iconSize,
              color: cs.onSecondaryContainer,
            ),
            const SizedBox(height: _iconGap),
            Text(
              option.title,
              style: theme.textTheme.labelMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: _textGap),
            Text(
              option.subtitle,
              style: theme.textTheme.labelSmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
