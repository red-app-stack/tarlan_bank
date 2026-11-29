import 'package:flutter_svg/svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassEngine, LiquidGlassLens;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/utils/themes/app_theme.dart';
import 'package:tarlan_bank/views/shared/glass_pill_button.dart';
import 'package:tarlan_bank/views/shared/section_header.dart';

void main() {
  setUpAll(() => LiquidGlassEngine.liteGlassOnSkia = true);

  testWidgets('section header shows title and right-aligned 12px action icon', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SectionHeader(
            title: 'Accounts',
            buttonLabel: 'Open New',
            buttonIcon: 'assets/icons/ic_add.svg',
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Accounts'), findsOneWidget);
    expect(find.text('Open New'), findsOneWidget);
    final icon = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(icon.width, 12);

    // Same button as GlassWidgetGrid._editButton: size, rim, touch and tint.
    final cs = AppTheme.lightTheme.colorScheme;
    final lens = tester.widget<LiquidGlassLens>(find.byType(LiquidGlassLens));
    expect(lens.style.shape?.cornerRadius, 32);
    expect(lens.style.color, cs.secondaryContainer);
    expect(lens.touch, isNotNull);
    final boxes = tester.widgetList<SizedBox>(
      find.ancestor(
        of: find.byType(LiquidGlassLens),
        matching: find.byType(SizedBox),
      ),
    );
    expect(boxes.any((box) => box.height == 32), isTrue);
    expect(boxes.any((box) => box.width == 110), isFalse);
    // Content-sized: finite and driven by the label, not a hardcoded width.
    final width = tester.getSize(find.byType(LiquidGlassLens)).width;
    expect(width, greaterThan(0));
    final label = tester.widget<Text>(find.text('Open New'));
    expect(label.style?.color, cs.onSecondaryContainer);
    expect(
      label.style?.fontSize,
      AppTheme.lightTheme.textTheme.labelMedium?.fontSize,
    );
    expect(icon.colorFilter, ColorFilter.mode(cs.onSecondaryContainer, BlendMode.srcIn));

    await tester.tap(find.text('Open New'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('section header without action renders only the title', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SectionHeader(title: 'Debit balance')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Debit balance'), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byType(LiquidGlassLens), findsNothing);
    final style = tester.widget<Text>(find.text('Debit balance')).style;
    expect(style?.fontSize, 12);
    expect(style?.height, closeTo(16 / 12, 0.001));
    expect(
      style?.color,
      Theme.of(tester.element(find.text('Debit balance')))
          .colorScheme
          .onSurface,
    );
  });

  testWidgets('action width follows the label, not a fixed 110pt box', (
    tester,
  ) async {
    Future<double> widthFor(String label) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SectionHeader(
              title: 'Accounts',
              buttonLabel: label,
              buttonIcon: 'assets/icons/ic_add.svg',
              onPressed: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(LiquidGlassLens)).width;
    }

    final short = await widthFor('Go');
    final long = await widthFor('Open a very long account');
    expect(long, greaterThan(short));
  });

  testWidgets('pill width follows the MediaQuery text scaler', (tester) async {
    Future<double> measure(double scale) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SectionHeader(
                title: 'Accounts',
                buttonLabel: 'Open New',
                buttonIcon: 'assets/icons/ic_add.svg',
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final pill = tester.getSize(find.byType(LiquidGlassLens)).width;
      final text = tester.getSize(find.text('Open New')).width;
      final chrome = 2 * GlassPillButton.sidePadding +
          GlassPillButton.gap +
          12;
      expect(pill, closeTo(text + chrome + 1, 1));
      return pill;
    }

    final normal = await measure(1.0);
    final large = await measure(1.5);
    expect(large, greaterThan(normal));
  });
}
