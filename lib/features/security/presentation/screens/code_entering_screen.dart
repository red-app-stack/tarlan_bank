import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/providers/service_providers.dart';
import 'package:tarlan_bank/app/shell/shell_hero.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show Routes, isShellOverlayPush, shellOverlayMarker, shellOverlayRoutes;
import 'package:tarlan_bank/core/router/shell_index_provider.dart'
    show pendingShellTabProvider, shellBranchHandleProvider, shellIndexProvider;
import 'package:tarlan_bank/core/storage/user_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/cached_user_avatar.dart';
import 'package:tarlan_bank/features/accounts/providers/accounts_providers.dart';
import 'package:tarlan_bank/features/auth/presentation/widgets/verification_dialog.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/security/data/pin_lockout_store.dart';
import 'package:tarlan_bank/features/security/domain/pin_gate.dart';
import 'package:tarlan_bank/features/security/domain/pin_lockout.dart';
import 'package:tarlan_bank/features/security/presentation/widgets/pin_code_indicators.dart';
import 'package:tarlan_bank/features/security/presentation/widgets/pin_keypad.dart';
import 'package:tarlan_bank/features/security/providers/pin_gate_provider.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Access-code gate. All dependencies arrive through Riverpod providers and
/// navigation uses go_router. The router supplies [createCode], [resetCode]
/// and [targetRoute] as query parameters; all are safely defaulted.
class CodeEnteringScreen extends ConsumerStatefulWidget {
  const CodeEnteringScreen({
    super.key,
    this.createCode = false,
    this.resetCode = false,
    this.targetRoute,
  });

  final bool createCode;
  final bool resetCode;
  final String? targetRoute;

  @override
  ConsumerState<CodeEnteringScreen> createState() => CodeEnteringScreenState();
}

class CodeEnteringScreenState extends ConsumerState<CodeEnteringScreen>
    with SingleTickerProviderStateMixin {
  final FocusNode _codeFocusNode = FocusNode();
  final LocalAuthentication _auth = LocalAuthentication();

  /// Horizontal shake is driven straight off the controller's linear 0..1
  /// value; a Curve subclass cannot be used because CurvedAnimation asserts
  /// that transform(1) is near 1, while a shake must end at rest (0).
  late final AnimationController _shakeController;
  final PinLockout _lockout = PinLockout();
  Timer? _lockoutTick;
  Duration _lockoutRemaining = Duration.zero;

  final int _codeLength = 4;
  String _enteredCode = '';
  int creationStage = 0;
  String createdCode = '';
  bool isCreatingCode = false;
  bool _biometricsEnabled = false;
  PinLockoutStore? _lockoutStore;
  bool _lockoutReady = false;
  bool _biometricPrompted = false;

  /// Keypad stays inert until the persisted streak has been restored.
  bool get _inputBlocked => !_lockoutReady || _lockout.isLocked;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _init();
  }

  Future<void> _init() async {
    final store = ref.read(secureStoreProvider);
    await store.loadSettings();
    // Restore before the first interactive frame so a restart during a
    // lockout cannot reset the countdown or the failure streak.
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid != null) {
      _lockoutStore = PinLockoutStore(store, uid);
      await _lockoutStore!.restore(_lockout);
    }
    final verification = ref.read(verificationServiceProvider);
    var creating = widget.createCode;
    if (!creating) creating = !(await verification.accessCodeExists());
    if (!mounted) return;
    setState(() {
      isCreatingCode = creating;
      _biometricsEnabled = store.currentSettings?.useBiometrics == true;
      _lockoutReady = true;
      _lockoutRemaining = _lockout.remaining;
    });
    if (_lockoutRemaining > Duration.zero) _startLockoutTick();
    if (widget.resetCode && !isCreatingCode) {
      // Deep link /codeEntering?mode=reset: open the old server's 6-digit
      // email confirmation flow once the first frame is mounted.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _requestReset(_currentEmail());
      });
    } else if (!_biometricPrompted &&
        _biometricsEnabled &&
        !isCreatingCode &&
        !_lockout.isLocked) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _authenticateWithBiometrics();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    final isLandscape = size.width > size.height;
    final l = AppLocalizations.of(context);
    final profile = ref.watch(userProfileProvider).value;
    final authUser = ref.watch(currentUserProvider);
    // Same fallback chain as the profile screen so the shared avatar and
    // greeting name always resolve to something displayable.
    final fullName = profile?.fullName ?? authUser?.email ?? l.unknown;
    final photoUrl = profile?.photoUrl ?? '';
    final email = profile?.email ?? authUser?.email ?? '';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        // removed full page padding, but add separate padding to elements to allow glass movement animations to flow freely without clipping edges
        child: isLandscape
            ? _buildLandscapeLayout(theme, size, fullName, email, photoUrl)
            : _buildPortraitLayout(theme, size, fullName, email, photoUrl),
      ),
    );
  }

  Widget _buildPortraitLayout(
    ThemeData theme,
    Size size,
    String fullName,
    String email,
    String photoUrl,
  ) {
    return Column(
      children: [
        const SizedBox(height: 16),
        _buildUserCard(theme, size, fullName, photoUrl),
        const SizedBox(height: 16),
        _buildAccessCodeTitle(theme),
        const SizedBox(height: 8),
        _buildAccessCodeLabel(theme),
        Spacer(),
        PinCodeIndicators(
          length: _codeLength,
          entered: _enteredCode,
          ready: _lockoutReady,
          locked: _lockout.isLocked,
          remaining: _lockoutRemaining,
          shake: _shakeController,
        ),
        const SizedBox(height: 8),
        PinKeypad(
          locked: _inputBlocked,
          showBiometric: !isCreatingCode && _biometricsEnabled,
          onDigit: (v) {
            if (_enteredCode.length < _codeLength) {
              setState(() => _enteredCode += v);
              _handleCodeEntry();
            }
          },
          onDelete: () {
            if (_enteredCode.isNotEmpty) {
              setState(
                () => _enteredCode = _enteredCode.substring(
                  0,
                  _enteredCode.length - 1,
                ),
              );
            }
          },
          onBiometric: _authenticateWithBiometrics,
        ),
        const SizedBox(height: 16),
        _buildForgotCodeButton(theme, email),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildLandscapeLayout(
    ThemeData theme,
    Size size,
    String fullName,
    String email,
    String photoUrl,
  ) {
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: Column(
            spacing: 24,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              _buildUserCard(theme, size, fullName, photoUrl),
              _buildForgotCodeButton(theme, email),
            ],
          ),
        ),
        Expanded(
          flex: 6,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              _buildAccessCodeLabel(theme),
              SizedBox(height: size.height * 0.02),
              PinCodeIndicators(
                length: _codeLength,
                entered: _enteredCode,
                ready: _lockoutReady,
                locked: _lockout.isLocked,
                remaining: _lockoutRemaining,
                shake: _shakeController,
              ),
              SizedBox(height: size.height * 0.02),
              Expanded(
                child: PinKeypad(
                  locked: _inputBlocked,
                  showBiometric: !isCreatingCode && _biometricsEnabled,
                  onDigit: (v) {
                    if (_enteredCode.length < _codeLength) {
                      setState(() => _enteredCode += v);
                      _handleCodeEntry();
                    }
                  },
                  onDelete: () {
                    if (_enteredCode.isNotEmpty) {
                      setState(
                        () => _enteredCode = _enteredCode.substring(
                          0,
                          _enteredCode.length - 1,
                        ),
                      );
                    }
                  },
                  onBiometric: _authenticateWithBiometrics,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Centered avatar + greeting name; the shared-element endpoint for
  /// [ShellHeroTags.avatar] so it flies with the shell top bar / profile.
  Widget _buildUserCard(
    ThemeData theme,
    Size size,
    String fullName,
    String photoUrl,
  ) {
    final cs = theme.colorScheme;
    // Same avatar scaling as the profile screen's shared endpoint.
    final avatarSize = 150 * size.width / 412;
    return Column(
      mainAxisSize: MainAxisSize.min,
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
        const SizedBox(height: 8),
        ShellHeroText(
          formatGreetingName(fullName),
          tag: ShellHeroTags.name,
          style: theme.textTheme.bodyLarge,
          maxLines: 1,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildAccessCodeTitle(ThemeData theme) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(l.auCodeTitle, style: theme.textTheme.displayMedium),
    );
  }

  Widget _buildAccessCodeLabel(ThemeData theme) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text(
        isCreatingCode
            ? (creationStage == 0
                  ? l.auCodeCreateSubtitle
                  : l.auCodeRepeatSubtitle)
            : l.auCodeEnterSubtitle,
        style: theme.textTheme.titleMedium?.copyWith(
          color: theme.colorScheme.outline,
          fontSize: 12,

          fontWeight: FontWeight.w400,
        ),
        textAlign: TextAlign.left,
      ),
    );
  }

  String _currentEmail() {
    final profile = ref.read(userProfileProvider).value?.email;
    return profile ?? ref.read(currentUserProvider)?.email ?? '';
  }

  /// Forgotten-PIN recovery: sends a 6-digit code through the old
  /// server (/auth/send-verification-code -> /auth/verify-code) and
  /// switches to creation only after that code is confirmed.
  Future<void> _requestReset(String email) async {
    if (email.trim().isEmpty) {
      final l = AppLocalizations.of(context);
      if (mounted) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.error,
          message: l.auEmailConfirmationRequired,
        );
      }
      return;
    }
    final verified = await showEmailConfirmationDialog(
      email: email,
      context: context,
    );
    if (!verified || !mounted) return;
    _lockout.reset();
    await _lockoutStore?.clear();
    _lockoutTick?.cancel();
    _lockoutTick = null;
    _lockoutRemaining = Duration.zero;
    ref.read(pinGateProvider.notifier).relock();
    setState(() {
      _enteredCode = '';
      createdCode = '';
      isCreatingCode = true;
      creationStage = 0;
    });
  }

  Widget _buildForgotCodeButton(ThemeData theme, String email) {
    final l = AppLocalizations.of(context);
    final isDisabled = isCreatingCode && creationStage == 0;

    return TextButton(
      // Low emphasis: muted label instead of the primary color.
      style: TextButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface,
        disabledForegroundColor: theme.colorScheme.onSurface.withValues(
          alpha: 0.38,
        ),
        textStyle: theme.textTheme.titleSmall?.copyWith(
          decoration: TextDecoration.underline,
        ),
      ),
      onPressed: isDisabled
          ? null
          : !isCreatingCode
          ? () => _requestReset(email)
          : creationStage == 1
          ? () {
              setState(() {
                _enteredCode = '';
                createdCode = '';
                creationStage = 0;
              });
            }
          : () {},
      child: Text(isCreatingCode ? l.auCodeResetButton : l.auCodeForgotButton),
    );
  }

  Future<void> _setUseBiometrics(bool value) async {
    final store = ref.read(secureStoreProvider);
    final current = await store.loadSettings() ?? UserSettings.defaults();
    await store.saveSettings(current.copyWith(useBiometrics: value));
    if (mounted) setState(() => _biometricsEnabled = value);
  }

  Future<void> _showBiometricDialog() async {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.auBiometricAuthTitle, style: theme.textTheme.titleLarge),
        content: Text(l.auBiometricAuthBody, style: theme.textTheme.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: theme.textButtonTheme.style,
            child: Text(l.auNo),
          ),
          TextButton(
            onPressed: () async {
              await _setUseBiometrics(true);
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            style: theme.textButtonTheme.style,
            child: Text(l.auYes),
          ),
        ],
      ),
    );
  }

  Future<void> _authenticateWithBiometrics() async {
    // Biometrics must not bypass an active lockout (including the cold-start
    // auto-prompt).
    debugPrint(
      'BIOMETRICS TRIGGERED WITH _biometricPrompted = $_biometricPrompted',
    );
    if (_inputBlocked) return;
    final l = AppLocalizations.of(context);
    var authenticated = false;
    try {
      final canCheckBiometrics = await _auth.canCheckBiometrics;
      if (canCheckBiometrics) {
        if (!_biometricsEnabled) await _showBiometricDialog();

        if (_biometricsEnabled) {
          _biometricPrompted = true;
          authenticated = await _auth.authenticate(
            localizedReason: l.auBiometricSignInReason,
            biometricOnly: true,
            sensitiveTransaction: true,
            authMessages: <AuthMessages>[
              AndroidAuthMessages(
                signInTitle: l.auBiometricSignInTitle,
                cancelButton: l.cancel,
                signInHint: ' ',
              ),
              IOSAuthMessages(
                localizedFallbackTitle: l.auBiometricFallbackTitle,
                cancelButton: l.cancel,
              ),
            ],
          );
        }
      } else if (mounted) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.auMessageTitle,
          message: l.auBiometricNotSupported,
        );
      }
    } catch (e) {
      if (mounted &&
          e is LocalAuthException &&
          e.code != LocalAuthExceptionCode.userCanceled) {
        showAppSnackBar(
          context,
          fromTop: true,
          endPositionOffset: 1,
          title: l.error,
          message: l.auBiometricUnavailable,
        );
      }
    }

    if (authenticated) {
      await _onAuthenticated();
    } else {
      ref.read(authStateServiceProvider).setIsLoggedIn(false);
    }
  }

  Future<void> _onAuthenticated({bool created = false}) async {
    _lockout.reset();
    await _lockoutStore?.clear();
    _lockoutTick?.cancel();
    _lockoutTick = null;
    _lockoutRemaining = Duration.zero;
    final authState = ref.read(authStateServiceProvider);
    authState.setAuthenticated(true);
    authState.setIsLoggedIn(true);
    ref.read(pinGateProvider.notifier).unlock();
    ref.invalidate(accountsProvider);
    if (created) {
      await _maybeShowBiometricSetup();
    } else {
      _handleMainNavigation();
    }
  }

  /// One-time offer after code creation. Skipped on devices without
  /// biometrics, and never shown twice (flag kept in secure storage).
  Future<void> _maybeShowBiometricSetup() async {
    final store = ref.read(secureStoreProvider);
    try {
      final shown = await store.read('biometric_setup_shown');
      if (shown == '1' || !mounted) {
        _handleMainNavigation();
        return;
      }
      final supported =
          await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
      if (!supported || !mounted) {
        _handleMainNavigation();
        return;
      }
      await store.write('biometric_setup_shown', '1');
      // Hold the code screen briefly before the full-screen offer.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      final target =
          resumablePinTarget(widget.targetRoute ?? '') ?? Routes.home;
      context.go(
        '${Routes.biometricSetup}?target=${Uri.encodeQueryComponent(target)}',
      );
    } catch (_) {
      if (mounted) _handleMainNavigation();
    }
  }

  Future<void> _handleCodeEntry() async {
    if (_enteredCode.length != _codeLength) return;
    final verification = ref.read(verificationServiceProvider);

    if (isCreatingCode) {
      if (creationStage == 0) {
        creationStage = 1;
        createdCode = _enteredCode;
        setState(() => _enteredCode = '');
      } else if (creationStage == 1) {
        if (createdCode == _enteredCode) {
          await verification.storeHashedCode(
            _enteredCode,
            uid: ref.read(currentUserProvider)?.uid,
          );
          await _onAuthenticated(created: true);
        } else {
          setState(() => _enteredCode = '');
          _shakeController.forward(from: 0);
          if (mounted) {
            final l = AppLocalizations.of(context);
            showAppSnackBar(
              context,
              fromTop: true,
              endPositionOffset: 1,
              title: l.error,
              message: l.auWrongAccessCode,
            );
          }
        }
      }
      return;
    }

    final isValid = await verification.verifyAccessCode(_enteredCode);
    if (isValid) {
      await _onAuthenticated();
    } else {
      await _registerWrongCode();
    }
  }

  Future<void> _registerWrongCode() async {
    _lockout.registerFailure();
    // Only failure and reset write to storage; the 1s countdown only reads
    // the in-memory absolute release time.
    await _lockoutStore?.save(_lockout);
    if (!mounted) return;
    setState(() {
      _enteredCode = '';
      _lockoutRemaining = _lockout.remaining;
    });
    _shakeController.forward(from: 0);
    if (_lockoutRemaining > Duration.zero) {
      // The countdown replaces the dots, so it is the error message.
      _startLockoutTick();
    } else {
      final l = AppLocalizations.of(context);
      showAppSnackBar(
        context,
        fromTop: true,
        endPositionOffset: 1,
        title: l.error,
        message: l.auWrongAccessCode,
      );
    }
  }

  void _startLockoutTick() {
    _lockoutTick?.cancel();
    _lockoutTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final remaining = _lockout.remaining;
      if (remaining <= Duration.zero) {
        _lockoutTick?.cancel();
        _lockoutTick = null;
      }
      setState(() => _lockoutRemaining = remaining);
    });
  }

  static const Set<String> _rootTabRoutes = {
    Routes.home,
    Routes.qr,
    Routes.menu,
  };

  bool _isRootTabRoute(String path) => _rootTabRoutes.contains(path);

  Future<void> _handleMainNavigation() async {
    if (!context.mounted) return;

    final target = widget.targetRoute == null
        ? null
        : resumablePinTarget(widget.targetRoute!);
    final destination = target ?? Routes.home;
    final targetPath = Uri.tryParse(destination)?.path ?? destination;

    final router = GoRouter.of(context);
    final currentPath = router.routerDelegate.currentConfiguration.uri.path;

    if (currentPath == targetPath) return;

    // 2. Branch/tab routes (/home, /qr, /menu and children): sync branch & go.
    int? branchIndex;
    if (targetPath == Routes.home || targetPath.startsWith('${Routes.home}/')) {
      branchIndex = 0;
    } else if (targetPath == Routes.qr ||
        targetPath.startsWith('${Routes.qr}/')) {
      branchIndex = 1;
    } else if (targetPath == Routes.menu ||
        targetPath.startsWith('${Routes.menu}/')) {
      branchIndex = 2;
    }

    if (branchIndex != null) {
      final isTabRoot =
          targetPath == Routes.home ||
          targetPath == Routes.qr ||
          targetPath == Routes.menu;

      ref.read(shellIndexProvider.notifier).setIndex(branchIndex);
      ref
          .read(shellBranchHandleProvider)
          .shell
          ?.goBranch(branchIndex, initialLocation: isTabRoot);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        router.go(destination);
      });
      return;
    }
    if (router.canPop()) {
      if (!_isRootTabRoute(currentPath)) {
        router.pop();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          router.go(destination);
        });
      } else {
        router.pushReplacement(destination);
      }

      return;
    }
    debugPrint('END?!');
    router.go(destination);
  }

  @override
  void dispose() {
    _lockoutTick?.cancel();
    _shakeController.dispose();
    _codeFocusNode.dispose();
    super.dispose();
  }
}
