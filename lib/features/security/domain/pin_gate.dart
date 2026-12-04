import 'package:tarlan_bank/core/router/routes.dart' show Routes;
import 'package:tarlan_bank/features/auth/domain/access_policy.dart'
    show AccessLevel, guestRoutes, loadingRouteFor;

/// Device PIN gate, deliberately separate from Firebase auth state.
///
/// Not entering the PIN does NOT block the app: the user keeps guest-level
/// access (home, menu, exchange rates). Only protected money features —
/// viewing accounts, transfers, history and settings — require the PIN.
enum PinGateStatus {
  /// Access-code existence is still being read from secure storage.
  checking,

  /// Full Firebase user, but no access code saved yet — creation flow.
  needsSetup,

  /// Access code exists, but this session has not unlocked it.
  locked,

  /// PIN or biometrics accepted for this process.
  unlocked,
}

class PinGateState {
  const PinGateState(this.status);

  final PinGateStatus status;
}

/// A signed-in user who has not entered the PIN this process is treated as a
/// guest for routing. Protected features then challenge for PIN/setup.

const List<String> _pinHostPrefixes = [Routes.menu, Routes.home];

bool isPinRoutePath(String path) {
  final normalized = Uri.tryParse(path)?.path ?? path;
  return normalized == Routes.codeEntering ||
      normalized.endsWith(Routes.codeEntering);
}

String pinEnteringPathForTarget(String? target) {
  final targetPath = Uri.tryParse(target ?? '')?.path ?? '';
  for (final prefix in _pinHostPrefixes) {
    if (targetPath == prefix || targetPath.startsWith('$prefix/')) {
      return '$prefix${Routes.codeEntering}';
    }
  }
  return '${Routes.home}${Routes.codeEntering}';
}

String? resumablePinTarget(String uriString) {
  final path = Uri.tryParse(uriString)?.path ?? uriString;
  if (path.isEmpty || path == Routes.loading || path == Routes.reauth) {
    return null;
  }
  if (isPinRoutePath(path)) return null;
  return uriString;
}

String pinRouteFor({required String location, String? mode}) {
  final query = <String, String>{};
  if (mode != null) query['mode'] = mode;
  final target = resumablePinTarget(location);
  if (target != null) query['target'] = target;
  return Uri(path: Routes.codeEntering, queryParameters: query).toString();
}

bool pinRequired(AccessLevel authLevel, PinGateStatus gate) =>
    authLevel == AccessLevel.full && gate != PinGateStatus.unlocked;

/// Where to send a protected-feature request before the PIN is entered.
String pinChallengeFor({
  required PinGateStatus gate,
  required String location,
}) {
  switch (gate) {
    case PinGateStatus.checking:
      return loadingRouteFor(location);
    case PinGateStatus.needsSetup:
      return pinRouteFor(location: location, mode: 'create');
    case PinGateStatus.locked:
      return pinRouteFor(location: location);
    case PinGateStatus.unlocked:
      return location;
  }
}

/// True while the app cannot yet tell where a user may go.
///
/// Only a FULL user waits for the device-code storage check (the gate decides
/// whether the PIN challenge applies). Signed-out users and guests never need
/// it, so they must not be held on the loading screen by a slow storage read.
bool accessChecksPending(AccessLevel authLevel, PinGateStatus gate) =>
    authLevel == AccessLevel.loading ||
    (authLevel == AccessLevel.full && gate == PinGateStatus.checking);

/// The loading route is internal: hand off once the storage check resolves,
/// preserving the original protected target from its query parameter.
String? loadingExitFor({
  required AccessLevel authLevel,
  required PinGateStatus gate,
  String? target,
}) {
  if (accessChecksPending(authLevel, gate)) return null;
  if (authLevel == AccessLevel.signedOut) return Routes.login;
  final destination = resumablePinTarget(target ?? '') ?? Routes.home;
  if (!pinRequired(authLevel, gate)) return destination;
  // The PIN is a feature gate, not an app gate: a locked user keeps the
  // guest-visible routes (home, menu...), so only a protected target is
  // challenged. Otherwise cold start would demand the code just to see home.
  final destinationPath = Uri.tryParse(destination)?.path ?? destination;
  if (guestRoutes.contains(destinationPath)) return destination;
  return gate == PinGateStatus.needsSetup
      ? pinRouteFor(location: destination, mode: 'create')
      : pinRouteFor(location: destination);
}

/// A full account that has not created its code on this device must never
/// inherit a previous account's PIN. Guests (null uid) are unaffected.
bool shouldResetCodeForLogin({
  required String? ownerUid,
  required String? fullUserUid,
}) {
  if (fullUserUid == null) return false;
  return ownerUid != fullUserUid;
}
