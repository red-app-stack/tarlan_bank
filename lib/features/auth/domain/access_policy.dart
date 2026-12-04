import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/features/auth/domain/auth_user.dart';

/// Route access policy for go_router (product decision 2026-11-20).
///
/// - signed out: auth screens only.
/// - guest (Firebase anonymous): main/menu, exchange rates, notifications.
///   No accounts, transfers, history, profile, cards or settings.
/// - full user: everything; login redirects to main.
///
/// Pure so the policy is unit-testable without a widget or Firebase app.
enum AccessLevel { loading, signedOut, guest, full }

const Set<String> publicRoutes = {
  Routes.login,
  Routes.reauth,
  Routes.codeEntering,
  Routes.verifyLink,
  Routes.verifyAction,
  Routes.loading,
};

/// Guest-visible routes. "Menu" is a tab inside [Routes.main], not a route.
/// Notifications have no route yet (currently behind profile) — add it here
/// when the screen is promoted for guests.
const Set<String> guestRoutes = {
  Routes.home,
  Routes.menu,
  Routes.convertation,
  ...publicRoutes,
};

AccessLevel accessLevel(AsyncValue<AuthUser?> auth) {
  if (auth.isLoading) return AccessLevel.loading;
  final user = auth.value;
  if (user == null) return AccessLevel.signedOut;
  return user.isAnonymous ? AccessLevel.guest : AccessLevel.full;
}

/// Completion belongs immediately after sign-in/register: the PIN and face
/// gates must not bounce it away or run before the form is filled. Both gates
/// still run afterwards, driven by `destinationAfterAuth` on save.
bool isPostAuthStep(String location) =>
    Uri.tryParse(location)?.path == Routes.completeProfile;

/// The loading route, carrying where the user was heading. `loadingExitFor`
/// (pin_gate.dart) reads `target` back once the checks end and decides between
/// that location and the access-code challenge.
String loadingRouteFor(String target) {
  final path = Uri.tryParse(target)?.path ?? target;
  if (target.isEmpty || path == Routes.loading) return Routes.loading;
  return Uri(
    path: Routes.loading,
    queryParameters: {'target': target},
  ).toString();
}

/// Returns the redirect target, or null when navigation may proceed.
///
/// [target] is the full requested URI (query included) to remember while the
/// auth stream is still resolving; it defaults to [location].
String? redirectFor({
  required AccessLevel level,
  required String location,
  String? target,
}) {
  switch (level) {
    case AccessLevel.loading:
      // Auth stream still resolving: no decision can be made yet, and showing
      // the requested screen would flash content before a possible bounce to
      // login or the code check. Hold everything except public screens on the
      // loading route; once the level changes, `loadingExitFor` hands off.
      return publicRoutes.contains(location)
          ? null
          : loadingRouteFor(target ?? location);
    case AccessLevel.signedOut:
      return publicRoutes.contains(location) ? null : Routes.login;
    case AccessLevel.guest:
      return guestRoutes.contains(location) ? null : Routes.login;
    case AccessLevel.full:
      return location == Routes.login ? Routes.home : null;
  }
}

/// Whether a denial should remember the destination for after auth.
/// Anonymous sign-in is explicitly not an auth success for this purpose.
bool shouldRememberAuthIntent(AccessLevel level, String location) {
  if (level == AccessLevel.full || level == AccessLevel.loading) return false;
  return !publicRoutes.contains(location) && !guestRoutes.contains(location);
}
