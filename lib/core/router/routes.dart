import 'package:flutter/foundation.dart' show immutable;
import 'package:go_router/go_router.dart' show GoRouter, ImperativeRouteMatch;
import 'package:tarlan_bank/features/security/domain/pin_gate.dart';

/// All route names live here; both routers and every screen import this file.
class Routes {
  /// Shell tab roots — order matches StatefulShellBranch order in app_router.
  static const home = '/home';
  static const qr = '/qr';
  static const menu = '/menu';

  /// Top-level screens outside the shell.
  static const payments = '/payments';
  static const transfers = '/transfers';
  static const cardDetails = '/cardDetails';
  static const createAccount = '/createAccount';

  /// Nested routes inside the shell branches.
  static const paymentsHistory = '/payments/history';
  static const homeTransfers = '/home/transfers';
  static const homePayments = '/home/payments';
  static const transfersPhone = '/transfers/phone';
  static const transfersSelf = '/transfers/self';
  static const transfersCard = '/transfers/card';
  static const transfersConvert = '/transfers/convert';
  static const transfersHistory = '/transfers/history';
  static const transfersDetails = '/transfers/details';
  static const menuSecurity = '/menu/security';
  static const menuInvestments = '/menu/investments';
  static const homeInvestments = '/home/investments';
  static const menuProfile = '/menu/profile';
  static const homeProfile = '/home/profile';
  static const homeChatbot = '/home/chatbot';
  static const menuChangePassword = '/menu/changePassword';
  static const menuLinkedAccounts = '/menu/linkedAccounts';
  static const menuChangePhone = '/menu/changePhone';
  static const menuChangeEmail = '/menu/changeEmail';
  static const menuLanguage = '/menu/language';
  static const menuAppearance = '/menu/appearance';

  /// Legacy aliases kept until every caller is migrated.

  static const loading = '/loading';

  static const main = '/main';
  // static const home = '/home';

  static const login = '/login';
  static const completeProfile = '/completeProfile';

  /// Firebase re-confirmation for sensitive actions (e.g. account deletion).
  static const reauth = '/reauth';
  static const codeEntering = '/codeEntering';
  static const homeCodeEntering = '/home/codeEntering';
  static const menuCodeEntering = '/menu/codeEntering';
  static const biometricSetup = '/biometricSetup';
  static const faceVerify = '/faceVerify';

  /// Firebase App Link callbacks — registered so GetX's Nav2 delegate does
  /// not render its default 'Route not found' page for an incoming link.
  static const verifyLink = '/__/auth/links';
  static const verifyAction = '/__/auth/action';

  static const chatbot = '/chatbot';
  static const profile = '/profile';

  static const paymentHistory = '/paymentHistory';
  static const transferHistory = '/transferHistory';
  static const transferDetails = '/transferDetails';
  static const investments = '/investments';
  static const changePassword = '/changePassword';
  static const linkedAccounts = '/linkedAccounts';

  static const phoneTransfer = '/phoneTransfer';
  static const selfTransfer = '/selfTransfer';
  static const cardTransfer = '/cardTransfer';
  static const convertation = '/convertation';
  static const qrTransfer = '/qrTransfer';

  static const securitySettings = '/securitySettings';
  // static const userChat = '/userChat';
}

/// Marker on overlay-route pushes so redirect knows the shell is underneath.
const String shellOverlayMarker = 'fromShell';

bool isShellOverlayPush(Object? extra) =>
    extra is Map && extra[shellOverlayMarker] == true;

const codeEnteringRoutes = {
  Routes.codeEntering,
  Routes.homeCodeEntering,
  Routes.menuCodeEntering,
};

const branchRootLocations = {
  Routes.home,
  Routes.menu,
  Routes.profile,
  Routes.menuSecurity,
  ...codeEnteringRoutes,
};

/// Pushed over the current screen so Back returns to the opening surface
/// instead of rebuilding a parent route that may be stale.
///
/// Detail routes reached from inside the shell (transfers/payments screens)
/// must be listed here too: without them `navigateToGlobal` uses `go()`,
/// which replaces the shell branch location and tears down its state, so
/// Back cannot return to the screen that opened them.
const shellOverlayRoutes = {
  Routes.cardDetails,
  Routes.createAccount,
  Routes.transfersPhone,
  Routes.transfersSelf,
  Routes.transfersCard,
  Routes.transfersConvert,
  Routes.transfersHistory,
  Routes.transfersDetails,
  Routes.paymentsHistory,
};

/// What the root shell (single MeshBackground owner) draws around a route.
/// The background is ALWAYS drawn; only the bars are per-route.

bool isBranchCodeEnteringPath(String path) =>
    path == Routes.codeEntering || codeEnteringRoutes.contains(path);

/// Maps any target location to the shell branch that should host `/$tab/codeEntering`.
String branchCodeEnteringFor(String targetLocation, {int? currentBranchIndex}) {
  final path = Uri.tryParse(targetLocation)?.path ?? targetLocation;
  // The shell's currentIndex is still the OLD tab while goBranch() is being
  // redirected, so a tab-rooted target decides the branch itself. The index is
  // only a fallback for overlay targets (e.g. /transfers/phone).
  if (path == Routes.menu || path.startsWith('${Routes.menu}/')) {
    return Routes.menuCodeEntering;
  }
  if (path == Routes.home || path.startsWith('${Routes.home}/')) {
    return Routes.homeCodeEntering;
  }
  return switch (currentBranchIndex) {
    2 => Routes.menuCodeEntering,
    _ => Routes.homeCodeEntering,
  };
}

@immutable
class ShellChrome {
  const ShellChrome({this.topBar = false, this.bottomNav = true});

  final bool topBar;
  final bool bottomNav;

  /// Background only: auth, PIN and face screens.
  static const none = ShellChrome(topBar: false, bottomNav: false);

  /// Background + bottom nav (default for every route not listed below).
  static const navOnly = ShellChrome();

  /// Background + bottom nav + shell top bar (tab roots).
  static const full = ShellChrome(topBar: true, bottomNav: true);
}

/// Auth-flow routes: keep the background, hide top and bottom bars. The bar
/// is UNMOUNTED here (chrome.none), so flights from its avatar are lost —
/// routes that need a flight partner must stay out of this set instead.
const authRoutes = {
  Routes.loading,
  Routes.login,
  Routes.completeProfile,
  Routes.reauth,
  Routes.verifyLink,
  Routes.verifyAction,
  // Routes.codeEntering stays OUT on purpose: its top bar hides via
  // ShellTopBarLayout.pinGate (visible: false) so the avatar hero partner
  // survives; authRoutes would unmount it and break the flight.
  Routes.faceVerify,
  Routes.biometricSetup,
};

/// Non-auth routes that should hide the bottom nav (empty on purpose: add a
/// route here to opt a single screen out). Matched by exact path.
const bottomNavHiddenRoutes = <String>{...codeEnteringRoutes};

/// Routes that show the shell top bar.
const topBarRoutes = branchRootLocations;

/// Single source of truth for per-route chrome.
ShellChrome shellChromeFor(String location) {
  final path = Uri.tryParse(location)?.path ?? location;
  if (authRoutes.contains(path)) return ShellChrome.none;
  if (isPinRoutePath(path) || isBranchCodeEnteringPath(path)) {
    return ShellChrome(bottomNav: false, topBar: true);
  }
  final topBar = topBarRoutes.contains(path);
  final bottomNav = !bottomNavHiddenRoutes.contains(path);
  return ShellChrome(topBar: topBar, bottomNav: bottomNav);
}

String currentTopLocation(GoRouter router) {
  var list = router.routerDelegate.currentConfiguration;
  while (list.isNotEmpty) {
    final last = list.last;
    if (last is! ImperativeRouteMatch) break; // go()-style match: done
    list = last.matches; // pushed (and possibly redirected) page
  }
  return list.uri.path;
}

/// How many pages deep the current configuration is (counts pushed pages).
int pushedDepth(GoRouter router) {
  var list = router.routerDelegate.currentConfiguration;
  var n = 0;
  while (list.isNotEmpty && list.last is ImperativeRouteMatch) {
    n++;
    list = (list.last as ImperativeRouteMatch).matches;
  }
  return n;
}

bool showShellTopBarFor(String location) => shellChromeFor(location).topBar;
