import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/router/glass_page_transition.dart';
import 'package:tarlan_bank/app/shell/app_shell.dart';
import 'package:tarlan_bank/app/shell/loading_screen.dart';
import 'package:tarlan_bank/app/shell/main_shell.dart';
import 'package:tarlan_bank/core/router/app_navigation.dart'
    show navigateToGlobal, rootNavigatorKey;
import 'package:tarlan_bank/core/router/auth_intent.dart';
import 'package:tarlan_bank/core/router/routes.dart'
    show
        Routes,
        branchCodeEnteringFor,
        isBranchCodeEnteringPath,
        isShellOverlayPush,
        shellOverlayRoutes;
import 'package:tarlan_bank/core/router/shell_index_provider.dart';
import 'package:tarlan_bank/core/widgets/placeholder_screen.dart';
import 'package:tarlan_bank/features/accounts/presentation/screens/card_details_screen.dart';
import 'package:tarlan_bank/features/accounts/presentation/screens/create_account_screen.dart';
import 'package:tarlan_bank/features/auth/domain/access_policy.dart';
import 'package:tarlan_bank/features/auth/presentation/screens/complete_profile_screen.dart';
import 'package:tarlan_bank/features/auth/presentation/screens/login_screen.dart';
import 'package:tarlan_bank/features/auth/presentation/screens/reauth_screen.dart';
import 'package:tarlan_bank/features/auth/presentation/screens/verification_link_screen.dart';
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart';
import 'package:tarlan_bank/features/chat/presentation/screens/chatbot_screen.dart';
import 'package:tarlan_bank/features/home/presentation/screens/home_screen.dart';
import 'package:tarlan_bank/features/investments/presentation/screens/investments_screen.dart';
import 'package:tarlan_bank/features/menu/presentation/screens/menu_screen.dart';
import 'package:tarlan_bank/features/notifications/domain/notification_deep_link.dart';
import 'package:tarlan_bank/features/notifications/providers/notification_providers.dart';
import 'package:tarlan_bank/features/payments/presentation/screens/payment_history_screen.dart';
import 'package:tarlan_bank/features/payments/presentation/screens/payments_screen.dart';
import 'package:tarlan_bank/features/profile/presentation/screens/profile_screen.dart';
import 'package:tarlan_bank/features/qr/presentation/screens/qr_screen.dart';
import 'package:tarlan_bank/features/security/domain/face_gate.dart';
import 'package:tarlan_bank/features/security/domain/pin_gate.dart';
import 'package:tarlan_bank/features/security/presentation/screens/biometric_setup_screen.dart';
import 'package:tarlan_bank/features/security/presentation/screens/code_entering_screen.dart';
import 'package:tarlan_bank/features/security/presentation/screens/face_verification_screen.dart';
import 'package:tarlan_bank/features/security/presentation/screens/security_settings_screen.dart';
import 'package:tarlan_bank/features/security/providers/face_gate_provider.dart';
import 'package:tarlan_bank/features/security/providers/pin_gate_provider.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/card_transfer_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/convert_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/phone_transfer_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/self_transfer_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/transaction_details_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/transfer_history_screen.dart';
import 'package:tarlan_bank/features/transactions/presentation/screens/transfers_screen.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

CustomTransitionPage<void> _overlayPage({
  required LocalKey key,
  required Widget child,
  required bool fromLeft,
}) => _slidePage(
  key: key,
  child: child,
  begin: fromLeft ? const Offset(-1, 0) : const Offset(1, 0),
);

CustomTransitionPage<void> _slidePage({
  required LocalKey key,
  required Widget child,
  required Offset begin,
  Duration duration = const Duration(milliseconds: 200),
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      );
    },
  );
}

CustomTransitionPage<void> _nestedPage({
  required LocalKey key,
  required Widget child,
}) => _slidePage(key: key, child: child, begin: const Offset(1, 0));

CustomTransitionPage<void> _fadePage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

/// A nested menu route that shows [PlaceholderScreen] until its screen exists.
GoRoute _menuPlaceholder(
  String path,
  String Function(AppLocalizations l) title,
) => GoRoute(
  path: path,
  pageBuilder: (context, state) {
    final l = AppLocalizations.of(context);
    return glassPage(
      key: state.pageKey,
      child: PlaceholderScreen(
        title: title(l),
        message: l.featurePlaceholderBody,
      ),
    );
  },
);

Future<void> showPinGate(
  BuildContext context, {
  required String targetLocation,
  String? mode,
}) async {
  final pinUri = pinRouteFor(location: targetLocation, mode: mode);
  await GoRouter.of(context).push(pinUri);
}

GoRoute _codeEnteringRoute({String path = '/codeEntering'}) => GoRoute(
  path: path,
  pageBuilder: (context, state) {
    final mode = state.uri.queryParameters['mode'];
    return glassPage(
      key: state.pageKey,
      child: CodeEnteringScreen(
        createCode: mode == 'create',
        resetCode: mode == 'reset',
        targetRoute: resumablePinTarget(
          state.uri.queryParameters['target'] ?? '',
        ),
      ),
    );
  },
);

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = _AuthListenable();
  ref.listen(authStateProvider, (_, _) => notifier.notify());
  ref.listen(pinGateProvider, (_, _) => notifier.notify());
  ref.listen(faceGateProvider, (_, _) => notifier.notify());
  late final GoRouter router;

  router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    refreshListenable: notifier,
    debugLogDiagnostics: true,
    redirect: (context, state) {
      final authLevel = accessLevel(ref.read(authStateProvider));
      final gate = ref.read(pinGateProvider).status;
      final location = state.matchedLocation;
      final uri = state.uri.toString();

      debugPrint(
        '[RouterRedirect] start loc=$location uri=$uri auth=$authLevel gate=$gate',
      );

      // The internal loading route hands off once the storage check ends.
      if (location == Routes.loading) {
        final exit = loadingExitFor(
          authLevel: authLevel,
          gate: gate,
          target: state.uri.queryParameters['target'],
        );
        debugPrint('[RouterRedirect] loading check -> exit=$exit');
        if (exit != null) {
          debugPrint('[RouterRedirect] returning loading exit -> $exit');
          return exit;
        }
      }

      // Profile completion is a direct continuation of sign-in: let it open
      // before the device PIN and liveness gates. Those still run after the
      // form is saved (see destinationAfterAuth).
      if (authLevel == AccessLevel.full && isPostAuthStep(location)) {
        debugPrint('[RouterRedirect] post-auth step ($location) -> null');
        return null;
      }

      // Checks still running for a full user: stay on the loading screen.
      // go_router refreshes by re-evaluating the last go() location (often a
      // stale /home), not the loading page on top, so without this rule that
      // evaluation would replace loading with the target and skip the code
      // decision. The screen itself navigates once the checks end. After the
      // screen has timed out the rule is off until the checks finish, so the
      // user is not bounced straight back.
      final timeout = ref.read(loadingTimeoutProvider);
      if (!accessChecksPending(authLevel, gate)) {
        timeout.expired = false;
      } else if (!timeout.expired &&
          authLevel == AccessLevel.full &&
          !publicRoutes.contains(location)) {
        final hold = loadingRouteFor(uri);
        debugPrint('[RouterRedirect] checks pending ($location) -> $hold');
        return hold;
      }

      // PIN comes FIRST: create it on a new device or confirm it on a new
      // login. Only then does the face check run, so the two gates cannot
      // bounce between /codeEntering and /faceVerify forever.
      final challenge = pinRequired(authLevel, gate);
      final face = ref.read(faceGateProvider);
      final faceChallenge = faceRequired(authLevel, face.status) && !challenge;

      debugPrint(
        '[RouterRedirect] gates challenge=$challenge faceStatus=${face.status} '
        'scanAfterPin=${face.scanAfterPin} faceChallenge=$faceChallenge',
      );

      if (location == Routes.faceVerify && !faceChallenge) {
        final target =
            resumableFaceTarget(state.uri.queryParameters['target']) ??
            Routes.home;
        debugPrint(
          '[RouterRedirect] on faceVerify without faceChallenge -> $target',
        );
        return target;
      }

      if (faceChallenge &&
          !faceExempt(location, scanAfterPin: face.scanAfterPin)) {
        final faceDest = faceRouteFor(uri);
        debugPrint(
          '[RouterRedirect] faceChallenge active from $location -> $faceDest',
        );
        return faceDest;
      }

      final isCodeEntering =
          location == Routes.codeEntering || isBranchCodeEnteringPath(location);

      if (isCodeEntering &&
          authLevel == AccessLevel.full &&
          !pinRequired(authLevel, gate)) {
        debugPrint(
          '[RouterRedirect] blocked already-authorized codeEntering ($location) -> ${Routes.home}',
        );
        return Routes.home;
      }

      // PIN is a feature gate, not an app gate: without it the user keeps
      // guest routes; protected money features challenge for PIN/setup.
      if (isPinRoutePath(location) && challenge) {
        debugPrint(
          '[RouterRedirect] pinRoutePath ($location) with challenge -> null',
        );
        return null;
      }

      final isPinChallengeLocation =
          isPinRoutePath(location) || isBranchCodeEnteringPath(location);

      // PIN is a feature gate, not an app gate: without it the user keeps
      // guest routes; protected money features challenge for PIN/setup.
      if (isPinChallengeLocation && challenge) {
        debugPrint(
          '[RouterRedirect] pinChallengeLocation ($location) with challenge -> null',
        );
        return null;
      }

      final level = challenge ? AccessLevel.guest : authLevel;
      final redirect = redirectFor(
        level: level,
        location: location,
        target: uri,
      );
      debugPrint(
        '[RouterRedirect] effectiveLevel=$level redirectFor=$redirect',
      );

      if (challenge && redirect == Routes.login) {
        if (isPinChallengeLocation) {
          debugPrint(
            '[RouterRedirect] challenge+login on pinChallengeLocation -> null',
          );
          return null;
        }
        final rawChallenge = pinChallengeFor(gate: gate, location: uri);
        final challengeUri = Uri.parse(rawChallenge);
        if (challengeUri.path == Routes.codeEntering) {
          final currentBranch = ref
              .read(shellBranchHandleProvider)
              .shell
              ?.currentIndex;
          final branchPath = branchCodeEnteringFor(
            location,
            currentBranchIndex: currentBranch,
          );
          final updated = challengeUri.replace(path: branchPath).toString();
          debugPrint(
            '[RouterRedirect] branch pin challenge -> $updated (branch=$currentBranch)',
          );
          return updated;
        }
        debugPrint('[RouterRedirect] pin challenge -> $rawChallenge');
        return rawChallenge;
      }

      // Cold/deep link to an overlay: land on the shell first, then let
      // MainShell push the overlay so the branch underneath is preserved.
      if (level == AccessLevel.full &&
          shellOverlayRoutes.contains(location) &&
          !isShellOverlayPush(state.extra)) {
        ref.read(pendingOverlayRouteProvider.notifier).request(location);
        debugPrint(
          '[RouterRedirect] queued overlay $location -> ${Routes.home}',
        );
        return Routes.home;
      }

      if (redirect == Routes.login &&
          shouldRememberAuthIntent(level, location)) {
        ref
            .read(pendingAuthIntentProvider.notifier)
            .request(AuthIntent(target: location, origin: Routes.home));
        debugPrint('[RouterRedirect] saved authIntent for $location');
      }

      debugPrint('[RouterRedirect] end -> $redirect');
      return redirect;
    },
    routes: [
      // Legacy alias: email-verification deep links still navigate to /main,
      // and the PIN challenge keeps it as the resume target. Without this
      // redirect the post-PIN context.go('/main') hits the errorBuilder.
      GoRoute(path: '/', redirect: (_, _) => Routes.home),
      GoRoute(path: Routes.main, redirect: (_, _) => Routes.home),
      // Legacy chat path now lives inside the shell's menu branch.
      GoRoute(path: Routes.chatbot, redirect: (_, _) => Routes.homeChatbot),
      // ONE root shell owns the mesh background (and the optional top/bottom
      // bars, see shellChromeFor in routes.dart). Every page below renders
      // inside it, so auth screens keep the background without a second
      // instance, and the bars are toggled per route instead of per shell.
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: Routes.loading,
            // No enter transition: the blurred, toned-down scrim must not fade
            // in (see loadingPage).
            pageBuilder: (_, state) => loadingPage(
              key: state.pageKey,
              child: LoadingScreen(target: state.uri.queryParameters['target']),
            ),
          ),
          GoRoute(
            path: Routes.reauth,
            pageBuilder: (_, state) =>
                glassPage(key: state.pageKey, child: const ReauthScreen()),
          ),
          GoRoute(
            path: Routes.login,
            pageBuilder: (_, state) =>
                glassPage(key: state.pageKey, child: const LoginPage()),
          ),
          GoRoute(
            path: Routes.completeProfile,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: const CompleteProfileScreen(),
            ),
          ),
          GoRoute(
            path: Routes.verifyLink,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: const VerificationLinkScreen(),
            ),
          ),
          GoRoute(
            path: Routes.verifyAction,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: const VerificationLinkScreen(),
            ),
          ),
          GoRoute(
            path: Routes.codeEntering,
            pageBuilder: (context, state) {
              final mode = state.uri.queryParameters['mode'];
              return glassPage(
                key: state.pageKey,
                child: CodeEnteringScreen(
                  createCode: mode == 'create',
                  resetCode: mode == 'reset',
                  targetRoute: resumablePinTarget(
                    state.uri.queryParameters['target'] ?? '',
                  ),
                ),
              );
            },
          ),
          GoRoute(
            path: Routes.faceVerify,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: FaceVerificationScreen(
                targetRoute: state.uri.queryParameters['target'],
              ),
            ),
          ),
          GoRoute(
            path: Routes.biometricSetup,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: BiometricSetupScreen(
                targetRoute: state.uri.queryParameters['target'],
              ),
            ),
          ),
          GoRoute(
            path: Routes.profile,
            pageBuilder: (_, state) =>
                glassPage(key: state.pageKey, child: const ProfileScreen()),
          ),
          StatefulShellRoute(
            builder: (context, state, navigationShell) =>
                MainShell(navigationShell: navigationShell),
            navigatorContainerBuilder: (context, navigationShell, children) =>
                GlassBranchContainer(
                  currentIndex: navigationShell.currentIndex,
                  children: children,
                ),
            branches: [
              StatefulShellBranch(
                preload: true,
                routes: [
                  GoRoute(
                    path: Routes.home,
                    builder: (_, _) => const HomeScreen(),
                    routes: [
                      // Widget-grid destinations stay inside the shell so the
                      // bottom nav survives; the shell top bar is hidden for these
                      // paths and each page brings its own glass title bar.
                      _codeEnteringRoute(path: 'codeEntering'),
                      GoRoute(
                        path: 'transfers',
                        pageBuilder: (_, state) => glassPage(
                          key: state.pageKey,
                          child: const TransfersScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'payments',
                        pageBuilder: (_, state) => glassPage(
                          key: state.pageKey,
                          child: const PaymentsScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'chatbot',
                        pageBuilder: (_, state) => glassPage(
                          key: state.pageKey,
                          child: const ChatBotScreen(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(path: Routes.qr, builder: (_, _) => const QRScreen()),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: Routes.menu,
                    builder: (_, _) => const MenuScreen(),
                    routes: [
                      _codeEnteringRoute(path: 'codeEntering'),
                      GoRoute(
                        path: 'security',
                        pageBuilder: (_, state) => glassPage(
                          key: state.pageKey,
                          child: const SecuritySettingsScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'investments',
                        pageBuilder: (_, state) => glassPage(
                          key: state.pageKey,
                          child: InvestmentsScreen(),
                        ),
                      ),
                      GoRoute(
                        path: 'changePassword',
                        pageBuilder: (context, state) => glassPage(
                          key: state.pageKey,
                          child: PlaceholderScreen(
                            title: AppLocalizations.of(context)
                                .changePasswordTitle,
                            message: AppLocalizations.of(context)
                                .featurePlaceholderBody,
                          ),
                        ),
                      ),
                      // Profile destinations whose screens are not built yet.
                      // Swap the builder for the real screen when it exists.
                      _menuPlaceholder('changePhone', (l) => l.phone),
                      _menuPlaceholder('changeEmail', (l) => l.email),
                      _menuPlaceholder('language', (l) => l.language),
                      _menuPlaceholder(
                        'appearance',
                        (l) => l.profileAppearanceLabel,
                      ),
                      GoRoute(
                        path: 'linkedAccounts',
                        pageBuilder: (context, state) => glassPage(
                          key: state.pageKey,
                          child: PlaceholderScreen(
                            title: AppLocalizations.of(context)
                                .linkedAccountsTitle,
                            message: AppLocalizations.of(context)
                                .featurePlaceholderBody,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: Routes.payments,
            // Old /payments links now land on the in-shell page; children stay
            // here as full-screen detail routes.
            redirect: (_, state) =>
                state.uri.path == Routes.payments ? Routes.homePayments : null,
            routes: [
              GoRoute(
                path: 'history',
                pageBuilder: (_, state) => glassPage(
                  key: state.pageKey,
                  child: PaymentHistoryScreen(),
                ),
              ),
            ],
          ),
          GoRoute(
            path: Routes.transfers,
            // Old /transfers links now land on the in-shell page; children stay
            // here as full-screen detail routes.
            redirect: (_, state) => state.uri.path == Routes.transfers
                ? Routes.homeTransfers
                : null,
            routes: [
              GoRoute(
                path: 'phone',
                pageBuilder: (_, state) =>
                    glassPage(key: state.pageKey, child: PhoneTransferScreen()),
              ),
              GoRoute(
                path: 'self',
                pageBuilder: (_, state) =>
                    glassPage(key: state.pageKey, child: SelfTransferScreen()),
              ),
              GoRoute(
                path: 'card',
                pageBuilder: (_, state) =>
                    glassPage(key: state.pageKey, child: CardTransferScreen()),
              ),
              GoRoute(
                path: 'convert',
                pageBuilder: (_, state) =>
                    glassPage(key: state.pageKey, child: ConvertScreen()),
              ),
              GoRoute(
                path: 'history',
                pageBuilder: (_, state) => glassPage(
                  key: state.pageKey,
                  child: TransferHistoryScreen(),
                ),
              ),
              GoRoute(
                path: 'details',
                pageBuilder: (_, state) => glassPage(
                  key: state.pageKey,
                  child: TransactionDetailsScreen(),
                ),
              ),
            ],
          ),
          // Create-account and card details are flat top-level destinations.
          // Pushed as overlays so Back returns to the grid/menu tile that opened
          // them, not a stale parent screen.
          GoRoute(
            path: Routes.createAccount,
            pageBuilder: (_, state) => glassPage(
              key: state.pageKey,
              child: CreateAccountScreen(
                accountType: state.uri.queryParameters['type'] ?? 'card',
              ),
            ),
          ),
          GoRoute(
            path: Routes.cardDetails,
            pageBuilder: (_, state) =>
                glassPage(key: state.pageKey, child: CardDetailsScreen()),
          ),
        ],
      ),
    ],
    // errorBuilder: (context, state) => Scaffold(
    //   body: Center(child: Text(AppLocalizations.of(context).errorGeneric)),
    // ),
  );

  // Notification taps (foreground/background/terminated) share one seam. The
  // post-frame callback guarantees the root navigator exists on cold start.
  void navigateToTap(RemoteMessage message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navigateToGlobal(notificationRouteFrom(message.data));
    });
  }

  final tapNotifier = ref.read(notificationTapProvider);
  void onTapChanged() {
    final message = ref.read(notificationServiceProvider).consumePendingTap();
    if (message != null) navigateToTap(message);
  }

  tapNotifier.addListener(onTapChanged);
  ref.onDispose(() => tapNotifier.removeListener(onTapChanged));
  final initialTap = ref.read(notificationServiceProvider).consumePendingTap();
  if (initialTap != null) navigateToTap(initialTap);

  ref.onDispose(router.dispose);
  return router;
});

class _AuthListenable extends ChangeNotifier {
  void notify() => notifyListeners();
}
