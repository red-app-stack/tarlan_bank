import 'dart:async';
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/providers/service_providers.dart';
import 'package:tarlan_bank/app/router/app_router.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart'
    show NotFoundFailure, ValidationFailure;
import 'package:tarlan_bank/core/locale/app_locale.dart';
import 'package:tarlan_bank/core/router/app_navigation.dart'
    show navigateResetGlobal, rootNavigatorKey;
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/core/theme/app_theme.dart';
import 'package:tarlan_bank/core/theme/theme_settings.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart'
    show AppSnackBar, showAppSnackBar;
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart'
    show
        authRepositoryProvider,
        authStateProvider,
        profileSessionUidProvider,
        userProfileProvider;
import 'package:tarlan_bank/features/auth/providers/email_link_provider.dart';
import 'package:tarlan_bank/features/notifications/providers/notification_providers.dart';
import 'package:tarlan_bank/features/security/presentation/widgets/inactivity_guard.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// Text for data-only FCM messages. Notification-payload messages are shown by
/// the system tray, and their text comes from the server payload.
String? notificationBannerText(RemoteMessage message) {
  final title = message.data['title']?.toString();
  final body =
      message.data['body']?.toString() ?? message.data['message']?.toString();
  final parts = <String>[
    if (title != null && title.isNotEmpty) title,
    if (body != null && body.isNotEmpty && body != title) body,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

class TarlanBankApp extends ConsumerStatefulWidget {
  const TarlanBankApp({super.key});

  @override
  ConsumerState<TarlanBankApp> createState() => _TarlanBankAppState();
}

class _TarlanBankAppState extends ConsumerState<TarlanBankApp> {
  ProviderSubscription<AsyncValue<Uri>>? _emailLinkSub;
  ProviderSubscription<AsyncValue<RemoteMessage>>? _notificationSub;
  ProviderSubscription? _profileSub;
  ProviderSubscription? _bootSub;
  bool _recoveringProfile = false;
  bool _bootSessionResolved = false;

  @override
  void initState() {
    super.initState();
    // Cold start with a persisted session: the ID token is already loaded, so
    // this is the one safe moment to enable profile reads without an explicit
    // login flow. Until the first settled auth event, no users/{uid} listener.
    _bootSub = ref.listenManual(authStateProvider, (previous, next) {
      // Riverpod 3 listener values are plain AsyncData: AsyncResult getters
      // such as hasValue do not exist on them at runtime.
      if (_bootSessionResolved || next is! AsyncData) return;
      _bootSessionResolved = true;
      final user = next.value;
      if (user != null && !user.isAnonymous) {
        ref.read(profileSessionUidProvider.notifier).confirm(user.uid);
      }
    });
    // listenManual lives for the whole app lifetime and is not re-subscribed
    // on rebuild (kitaphub pattern).
    _emailLinkSub = ref.listenManual(emailLinkUriProvider, (previous, next) {
      final uri = next.value;
      if (uri != null) unawaited(handleEmailLink(ref, uri));
    });
    // Notification-payload messages already get a system notification; show
    // an in-app banner only for data-only messages (nothing else displays).
    _notificationSub = ref.listenManual(notificationMessageProvider, (
      previous,
      next,
    ) {
      final message = next.value;
      if (message == null || message.notification != null) return;
      final text = notificationBannerText(message);
      if (text == null || rootNavigatorKey.currentContext == null) return;
      AppSnackBar.info(text, fromTop: true);
    });
    // Corrupt profile data: wipe the local account/PIN and restart auth.
    _profileSub = ref.listenManual(userProfileProvider, (previous, next) {
      final error = next.error;
      // Only corrupt/missing profile records trigger the local wipe; an
      // offline Firestore read must not delete a valid PIN.
      if (_recoveringProfile ||
          error == null ||
          (error is! ValidationFailure && error is! NotFoundFailure)) {
        return;
      }
      _recoveringProfile = true;
      unawaited(_recoverFromBadUserData());
    });
  }

  Future<void> _recoverFromBadUserData() async {
    try {
      await ref.read(userDataRecoveryProvider).call();
      await ref.read(authRepositoryProvider).logout();
      await navigateResetGlobal(Routes.login);
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // The Navigator's own context has no Overlay ancestor: use the
        // OverlayState's context, which is where showAppSnackBar inserts.
        final overlayContext = rootNavigatorKey.currentState?.overlay?.context;
        if (overlayContext == null || !overlayContext.mounted) return;
        final l = AppLocalizations.of(overlayContext);
        showAppSnackBar(
          overlayContext,
          title: l.errorGeneric,
          message: l.dataRecoveryMessage,
          fromTop: true,
        );
      });
    } catch (error) {
      debugPrint('Profile recovery failed: $error');
    } finally {
      if (mounted) _recoveringProfile = false;
    }
  }

  @override
  void dispose() {
    _bootSub?.close();
    _profileSub?.close();
    _emailLinkSub?.close();
    _notificationSub?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Token registration/unregistration follows the full-user auth state.
    ref.watch(notificationAuthBindingProvider);
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    AppSnackBar.initFromRouter(router);

    return InactivityGuard(
      child:
          // AnnotatedRegion<SystemUiOverlayStyle>(value: const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarBrightness: ), child:
          MaterialApp.router(
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            routerConfig: router,
            locale: ref.watch(localeProvider),
            localeResolutionCallback: (locale, supportedLocales) {
              if (locale == null) return null;
              for (final supported in supportedLocales) {
                if (supported.languageCode == locale.languageCode) {
                  return supported;
                }
              }
              return supportedLocales.first;
            },
            // material_ui owns MaterialLocalizations; Flutter's global delegate is
            // a different (deprecated in 3.50) type — never mix them.
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              final topPadding = MediaQuery.paddingOf(context).top;
              final cs = Theme.of(context).colorScheme;

              return Stack(
                fit: StackFit.expand,
                children: [
                  ?child,
                  if (topPadding > 0)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: topPadding,
                      child: IgnorePointer(
                        child: ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                            child: ColoredBox(
                              color: cs.surface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      // ),
    );
  }
}
