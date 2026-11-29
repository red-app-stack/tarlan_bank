import 'package:flutter_test/flutter_test.dart';
import 'package:tarlan_bank/core/router/routes.dart';

void main() {
  group('shell top-bar visibility', () {
    test('shown on branch roots', () {
      for (final route in branchRootLocations) {
        expect(showShellTopBarFor(route), isTrue, reason: route);
      }
      expect(showShellTopBarFor(Routes.qr), isTrue);
    });

    test('create-account and card details are flat overlays', () {
      expect(Routes.cardDetails, isNot(contains('/accounts')));
      expect(Routes.cardDetails.startsWith('/'), isTrue);
      expect(Routes.createAccount, isNot(contains('/accounts')));
      expect(shellOverlayRoutes, contains(Routes.cardDetails));
      expect(shellOverlayRoutes, contains(Routes.createAccount));
      expect(showShellTopBarFor(Routes.cardDetails), isFalse);
      expect(showShellTopBarFor(Routes.createAccount), isFalse);
    });

    test('hidden on every nested screen from all branches', () {
      const nested = [
        Routes.paymentsHistory,
        Routes.transfersPhone,
        Routes.transfersSelf,
        Routes.transfersCard,
        Routes.transfersConvert,
        Routes.transfersHistory,
        Routes.transfersDetails,
        Routes.cardDetails,
        Routes.menuSecurity,
        Routes.menuInvestments,
        Routes.menuChangePassword,
        Routes.menuLinkedAccounts,
      ];
      for (final route in nested) {
        expect(showShellTopBarFor(route), isFalse, reason: route);
      }
    });
  });
}
