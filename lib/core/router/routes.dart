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
  static const menuProfile = '/menu/profile';
  static const menuChatbot = '/menu/chatbot';
  static const menuChangePassword = '/menu/changePassword';
  static const menuLinkedAccounts = '/menu/linkedAccounts';

  /// Legacy aliases kept until every caller is migrated.

  static const loading = '/loading';

  static const main = '/main';
  // static const home = '/home';

  static const login = '/login';
  static const completeProfile = '/completeProfile';

  /// Firebase re-confirmation for sensitive actions (e.g. account deletion).
  static const reauth = '/reauth';
  static const codeEntering = '/codeEntering';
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

/// Shell chrome is shown on every branch root, including the QR tab.
const branchRootLocations = {Routes.home, Routes.qr, Routes.menu};

/// Pushed over the current screen so Back returns to the opening surface
/// instead of rebuilding a parent route that may be stale.
const shellOverlayRoutes = {
  Routes.profile,
  Routes.chatbot,
  Routes.cardDetails,
  Routes.createAccount,
};

bool showShellTopBarFor(String location) =>
    branchRootLocations.contains(location);
