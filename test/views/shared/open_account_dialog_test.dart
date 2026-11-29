import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassEngine;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/generated/app_localizations.dart';
import 'package:tarlan_bank/utils/themes/app_theme.dart';
import 'package:tarlan_bank/views/shared/open_account_dialog.dart';

void main() {
  setUpAll(() => LiquidGlassEngine.liteGlassOnSkia = true);

  late AccountProduct? result;
  var resolved = false;

  Widget host({Locale locale = const Locale('en')}) {
    result = null;
    resolved = false;
    return MaterialApp(
      theme: AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                result = await showOpenAccountDialog(context);
                resolved = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the three products and the first one\'s benefits', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Open an account'), findsOneWidget);
    expect(find.text('Current'), findsOneWidget);
    expect(find.text('Deposit'), findsOneWidget);
    expect(find.text('Credit'), findsOneWidget);
    expect(find.text('For everyday payments and transfers'), findsOneWidget);
    expect(find.text('What you get'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('choosing a product swaps the benefits in place', (tester) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deposit'));
    await tester.pumpAndSettle();
    expect(find.text('Grow your savings at favorable terms'), findsOneWidget);
    expect(find.text('For everyday payments and transfers'), findsNothing);

    await tester.tap(find.text('Credit'));
    await tester.pumpAndSettle();
    expect(find.text('A cash loan, online, up to 7,000,000 KZT'), findsOneWidget);
    expect(find.text('Grow your savings at favorable terms'), findsNothing);
  });

  testWidgets('Continue resolves with the selected product', (tester) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deposit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(resolved, isTrue);
    expect(result, AccountProduct.deposit);
    expect(find.text('Open an account'), findsNothing);
  });

  testWidgets('closing resolves with null', (tester) async {
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(resolved, isTrue);
    expect(result, isNull);
  });

  testWidgets('product names match the create-account route types', (_) async {
    expect(
      AccountProduct.values.map((p) => p.name),
      ['current', 'deposit', 'credit'],
    );
  });

  testWidgets('renders in Russian and Kazakh without overflow', (tester) async {
    for (final locale in const [Locale('ru'), Locale('kk')]) {
      await tester.pumpWidget(host(locale: locale));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: locale.languageCode);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
    }
  });
}
