import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassEngine, LiquidGlassLens, LiquidGlassShape;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/utils/themes/app_theme.dart';
import 'package:tarlan_bank/utils/themes/glass_settings.dart';
import 'package:tarlan_bank/views/shared/liquid_motion.dart';

void main() {
  setUpAll(() => LiquidGlassEngine.liteGlassOnSkia = true);

  testWidgets('LiquidPress taps, squashes while held and springs back', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidPress(
              onTap: () => taps++,
              child: const SizedBox(width: 80, height: 80),
            ),
          ),
        ),
      ),
    );

    double scale() => tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(scale(), 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(LiquidPress)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(scale(), lessThan(1));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(taps, 1);
  });

  testWidgets('LiquidPress with no onTap does nothing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidPress(child: SizedBox(width: 80, height: 80)),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(LiquidPress)),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      1,
    );
    await gesture.up();
  });

  testWidgets('LiquidSelectionBar capsule stretches in flight and settles', (
    tester,
  ) async {
    final theme = AppTheme.lightTheme;
    const shape = LiquidGlassShape.continuousRoundedRectangle(
      cornerRadius: 28,
    );
    Widget bar(int selected) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: LiquidSelectionBar(
              selected: selected,
              count: 3,
              height: 64,
              inset: 6,
              barStyle: themedGlassStyle(theme, shape: shape),
              capsuleStyle: themedGlassStyle(theme, shape: shape, blur: 0),
              itemBuilder: (context, index) => Center(child: Text('tab$index')),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(bar(0));
    // Bar lens first, capsule lens last.
    final capsule = find.byType(LiquidGlassLens).last;
    final barLeft = tester.getTopLeft(find.byType(LiquidGlassLens).first).dx;
    // User-fixed layout: the 300px nav reserves 32px on each side, so the
    // bar is 236x64 and each of the 3 item cells is 78.67 wide.
    expect(
      tester.getSize(find.byType(LiquidGlassLens).first),
      const Size(236, 64),
    );
    final itemWidth = (300 - 64) / 3;
    final restWidth = itemWidth - 12;
    expect(tester.getSize(capsule).width, closeTo(restWidth, 0.01));
    expect(tester.getSize(capsule).height, 52);
    expect(
      tester.getCenter(capsule).dx,
      closeTo(barLeft + itemWidth / 2, 0.01),
    );

    await tester.pumpWidget(bar(2));
    await tester.pump(const Duration(milliseconds: 60));
    // In flight: longer than at rest, thinner than at rest.
    expect(tester.getSize(capsule).width, greaterThan(restWidth));
    expect(tester.getSize(capsule).height, lessThan(52));

    await tester.pumpAndSettle();
    expect(tester.getSize(capsule).width, closeTo(restWidth, 0.5));
    expect(tester.getSize(capsule).height, closeTo(52, 0.5));
    expect(
      tester.getCenter(capsule).dx,
      closeTo(barLeft + 2.5 * itemWidth, 0.5),
    );
  });
}
