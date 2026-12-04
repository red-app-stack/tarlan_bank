import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/types/auth_messages_ios.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/providers/service_providers.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/errors/firebase_error_mapping.dart'
    show deleteReauthHint;
import 'package:tarlan_bank/core/platform/screen_protect_service.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/storage/secure_store.dart';
import 'package:tarlan_bank/core/storage/user_settings.dart';
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/theme/theme_settings.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/glass_switch.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart';
import 'package:tarlan_bank/core/widgets/screen_padding.dart';
import 'package:tarlan_bank/core/widgets/section_header.dart';
import 'package:tarlan_bank/features/auth/presentation/widgets/verification_dialog.dart';
import 'package:tarlan_bank/features/auth/providers/account_deletion.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/auth/providers/reauth_provider.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// The three on/off preferences on this screen. Each one maps to exactly one
/// field of [UserSettings] (see [_SecuritySettingsScreenState._load] and
/// [_SecuritySettingsScreenState._save]).
enum _Toggle { screenProtection, biometricLogin, biometricOperations }

/// Security preferences. Every service is read from a Riverpod provider and
/// navigation/dialogs use go_router + showDialog, no GetX service locator.
class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  late final SecureStore _secureStore = ref.read(secureStoreProvider);
  final LocalAuthentication _auth = LocalAuthentication();

  bool _authInProgress = false;
  bool _canCheckBiometrics = false;
  bool _deleting = false;

  final Map<_Toggle, bool> _toggles = {
    _Toggle.screenProtection: true,
    _Toggle.biometricLogin: false,
    _Toggle.biometricOperations: false,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ── Persistence ──────────────────────────────────────────────────────────

  Future<void> _load() async {
    final settings = await _secureStore.loadSettings();
    if (settings != null && mounted) {
      setState(() {
        _toggles[_Toggle.screenProtection] = settings.screenProtection;
        _toggles[_Toggle.biometricLogin] = settings.useBiometrics;
        _toggles[_Toggle.biometricOperations] = settings.biometricOperations;
      });
    }
    _canCheckBiometrics = await _auth.canCheckBiometrics;
  }

  Future<void> _save() async {
    final screenProtection = _toggles[_Toggle.screenProtection] ?? false;

    if (screenProtection) {
      await ScreenProtect.enable();
    } else {
      await ScreenProtect.disable();
    }

    await _secureStore.saveSettings(
      UserSettings(
        themeMode: ref.read(themeModeProvider),
        useBiometrics: _toggles[_Toggle.biometricLogin] ?? false,
        screenProtection: screenProtection,
        biometricOperations: _toggles[_Toggle.biometricOperations] ?? false,
      ),
    );
  }

  // ── Feedback and authentication ──────────────────────────────────────────

  void _showError(String message) {
    if (!mounted) return;
    showAppSnackBar(
      context,
      fromTop: true,
      endPositionOffset: 1,
      title: AppLocalizations.of(context).error,
      message: message,
    );
  }

  Future<bool> _authenticate({String? hint}) async {
    final l = AppLocalizations.of(context);
    if (_authInProgress) return false;

    setState(() => _authInProgress = true);
    try {
      if (!_canCheckBiometrics) {
        _showError(l.auBiometricUnavailableDevice);
        return false;
      }

      return await _auth.authenticate(
        localizedReason: l.auBiometricAuthBody,
        biometricOnly: true,
        sensitiveTransaction: true,
        authMessages: [
          AndroidAuthMessages(
            signInHint: hint ?? ' ',
            signInTitle: l.auBiometricAuthTitle,
            cancelButton: l.cancel,
          ),
          IOSAuthMessages(
            localizedFallbackTitle: l.auBiometricFallbackTitle,
            cancelButton: l.cancel,
          ),
        ],
      );
    } catch (_) {
      _showError(l.auBiometricUnavailable);
      return false;
    } finally {
      if (mounted) setState(() => _authInProgress = false);
    }
  }

  // ── Actions ──────────────────────────────────────────────────────────────

  /// Turning a toggle ON needs a biometric check; turning it OFF does not.
  Future<void> _onToggle(_Toggle toggle, bool value) async {
    final l = AppLocalizations.of(context);
    if (_authInProgress) return;

    if (value && !await _authenticate(hint: l.auBiometricChangeHint)) {
      _showError(l.auBiometricAuthRequired);
      return;
    }

    setState(() => _toggles[toggle] = value);
    await _save();
  }

  Future<void> _onLinkTap(_SecurityLink link) async {
    final l = AppLocalizations.of(context);

    if (link.requiresAuth && _canCheckBiometrics) {
      if (!await _authenticate(hint: l.auBiometricChangeHint)) {
        _showError(l.auBiometricAuthRequired);
        return;
      }
    }
    if (mounted) context.go(link.route);
  }

  Future<void> _requestDelete() async {
    final l = AppLocalizations.of(context);
    try {
      if (_canCheckBiometrics) {
        if (await _authenticate(hint: l.auDeleteConfirmHint)) {
          await _deleteAccount();
        }
      } else if (mounted) {
        _showError(l.auEmailConfirmationRequired);
        if (await showEmailConfirmationDialog(
          email: ref.read(currentUserProvider)?.email ?? '',
          context: context,
        )) {
          await _deleteAccount();
        }
      }
    } catch (_) {
      _showError(l.auConfirmationRequired);
    }
  }

  Future<void> _deleteAccount() async {
    final l = AppLocalizations.of(context);
    if (_deleting) return;

    setState(() => _deleting = true);
    try {
      await deleteAccountAndReset(ref);
      if (mounted) context.go(Routes.login);
    } on AppFailure catch (e) {
      if (!mounted) return;
      if (deleteReauthHint(e)) {
        // Firebase wants a fresh credential; let the dedicated screen collect
        // it, then finish the same pending action.
        ref
            .read(pendingReauthActionProvider.notifier)
            .request(PendingReauthAction.deleteAccount);
        context.go(Routes.reauth);
        return;
      }
      _showError(l.auDeleteFailed);
    } catch (_) {
      _showError(l.auDeleteFailed);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  List<_SecurityLink> _links(AppLocalizations l) => [
    _SecurityLink(
      icon: AppIcons.lock,
      title: l.auChangePassword,
      route: Routes.changePassword,
      requiresAuth: true,
    ),
    _SecurityLink(
      icon: AppIcons.accessCode,
      title: l.auChangeAccessCode,
      route:
          '${Routes.codeEntering}?mode=create&target='
          '${Uri.encodeQueryComponent(Routes.menuSecurity)}',
      requiresAuth: true,
    ),
  ];

  List<_SecurityToggle> _switches(AppLocalizations l) => [
    _SecurityToggle(
      toggle: _Toggle.screenProtection,
      icon: AppIcons.screenProtect,
      title: l.auScreenProtectionTitle,
      subtitle: l.auScreenProtectionDesc,
    ),
    _SecurityToggle(
      toggle: _Toggle.biometricLogin,
      icon: AppIcons.fingerprint,
      title: l.auAuthorizationTitle,
      subtitle: l.auBiometricLoginDesc,
    ),
    _SecurityToggle(
      toggle: _Toggle.biometricOperations,
      icon: AppIcons.biometry,
      title: l.auBiometricOperationsTitle,
      subtitle: l.auBiometricOperationsDesc,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: false,
        bottom: false,
        child:
            // ScrollConfiguration(
            // behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
            // child: SingleChildScrollView(
            Padding(
              padding: screenPadding,
              child: Column(
                spacing: 24,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(title: l.auSettingsTitle),
                  Column(
                    spacing: 12,
                    children: [
                      for (final link in _links(l))
                        _LinkTile(link: link, onTap: () => _onLinkTap(link)),
                      for (final item in _switches(l))
                        _SwitchTile(
                          item: item,
                          value: _toggles[item.toggle] ?? false,
                          onChanged: (value) => _onToggle(item.toggle, value),
                        ),
                    ],
                  ),
                  Spacer(),
                  TextButton(
                    onPressed: _requestDelete,
                    child: Text(
                      l.auDeleteAccountRequest,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: Color(0xffff6767)),
                    ),
                  ),
                ],
              ),
              // ),
            ),
      ),
    );
  }
}

// ── Data ───────────────────────────────────────────────────────────────────

/// A row that navigates somewhere.
class _SecurityLink {
  const _SecurityLink({
    required this.icon,
    required this.title,
    required this.route,
    this.requiresAuth = false,
  });

  final String icon;
  final String title;
  final String route;
  final bool requiresAuth;
}

/// A row with an on/off switch.
class _SecurityToggle {
  const _SecurityToggle({
    required this.toggle,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final _Toggle toggle;
  final String icon;
  final String title;
  final String subtitle;
}

// ── Widgets ────────────────────────────────────────────────────────────────

/// Navigation row: `secondaryContainer` glass, the whole tile is tappable.
class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.link, required this.onTap});

  final _SecurityLink link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _GlassTile(
      accent: cs.secondaryContainer,
      iconColor: cs.onSecondaryContainer,
      icon: link.icon,
      title: link.title,
      onTap: onTap,
      trailing: Icon(Icons.chevron_right_rounded, size: 24),
    );
  }
}

/// Preference row: `primaryContainer` glass with a [GlassSwitch].
class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.item,
    required this.value,
    required this.onChanged,
  });

  final _SecurityToggle item;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _GlassTile(
      accent: cs.primaryContainer,
      iconColor: cs.onPrimaryContainer,
      icon: item.icon,
      title: item.title,
      subtitle: item.subtitle,
      trailing: GlassSwitch(
        value: value,
        onChanged: onChanged,
        semanticLabel: item.title,
      ),
    );
  }
}

/// The glass container every row sits in: icon, title (labelMedium), optional
/// subtitle (labelSmall) and an optional trailing widget.
///
/// Passing [onTap] makes the whole tile a button that squashes and flexes
/// under the finger; without it the tile is static (the trailing widget
/// handles its own taps).
class _GlassTile extends StatelessWidget {
  const _GlassTile({
    required this.accent,
    required this.iconColor,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final Color accent;
  final Color iconColor;
  final String icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  static const double _iconSize = 24;
  static const LiquidGlassShape _shape = LiquidGlassShape.squircle(
    cornerRadius: 56,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = this.subtitle;
    final trailing = this.trailing;
    final onTap = this.onTap;

    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        spacing: 16,
        children: [
          SvgPicture.asset(
            icon,
            width: _iconSize,
            height: _iconSize,
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: theme.textTheme.labelSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );

    return LiquidGlassLens(
      style: themedGlassStyle(
        theme,
        shape: _shape,
        accent: accent,
        blur: scrollGlassBlur,
      ),
      touch: onTap == null
          ? null
          : const LiquidGlassTouch.flexing(LiquidGlassFlex()),
      child: onTap == null
          ? content
          : LiquidPress(
              semanticLabel: title,
              onTap: onTap,
              pressedScale: 0.97,
              child: content,
            ),
    );
  }
}

class _DeleteAccountButton extends StatelessWidget {
  const _DeleteAccountButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: () {},
        borderRadius: BorderRadius.circular(30),
        splashFactory: InkRipple.splashFactory,
        splashColor: error.withValues(alpha: 0.08),
        highlightColor: error.withValues(alpha: 0.04),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: error),
          ),
        ),
      ),
    );
  }
}
