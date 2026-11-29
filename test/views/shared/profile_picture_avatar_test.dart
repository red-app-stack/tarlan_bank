import 'package:flutter_svg/svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassEngine, LiquidGlassLens;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/generated/app_localizations.dart';
import 'package:tarlan_bank/utils/themes/app_theme.dart';
import 'package:tarlan_bank/views/shared/app_icons.dart';
import 'package:tarlan_bank/views/shared/cached_user_avatar.dart';
import 'package:tarlan_bank/views/shared/liquid_motion.dart' show LiquidPress;
import 'package:tarlan_bank/views/shared/profile_picture_avatar.dart';

void main() {
  setUpAll(() => LiquidGlassEngine.liteGlassOnSkia = true);

  Widget avatar({
    String photoUrl = '',
    VoidCallback? onTap,
    bool editable = true,
  }) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: ProfilePictureAvatar(
            photoUrl: photoUrl,
            fullName: 'John Doe',
            size: 96,
            onTap: onTap,
            editable: editable,
          ),
        ),
      ),
    );
  }

  bool isAsset(SvgPicture icon, String asset) =>
      (icon.bytesLoader as SvgAssetLoader).assetName == asset;

  testWidgets('no photo shows the add SVG and no edit glass', (tester) async {
    await tester.pumpWidget(avatar());
    await tester.pump();

    expect(find.byType(CachedUserAvatar), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is SvgPicture && isAsset(w, AppIcons.add),
      ),
      findsOneWidget,
    );
    expect(find.byType(LiquidGlassLens), findsNothing);
  });

  testWidgets(
    'photo shows the cached avatar and a circular glass edit button',
    (tester) async {
      await tester.pumpWidget(
        avatar(photoUrl: 'https://example.com/photo.jpg'),
      );
      await tester.pump();

      expect(find.byType(CachedUserAvatar), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) => w is SvgPicture && isAsset(w, AppIcons.edit),
        ),
        findsOneWidget,
      );
      final lenses = tester
          .widgetList<LiquidGlassLens>(find.byType(LiquidGlassLens))
          .toList();
      expect(lenses.length, 1);
      // A full circle: corner radius is half the 96 * 0.34 badge.
      expect(lenses.single.style.shape?.cornerRadius, closeTo(16.32, 0.001));
    },
  );

  testWidgets('onTap overrides picking so registration can pick first', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(avatar(onTap: () => taps++));
    await tester.pump();

    await tester.tap(find.byType(LiquidPress));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('display-only avatar has no tap and no edit button', (
    tester,
  ) async {
    await tester.pumpWidget(
      avatar(photoUrl: 'https://example.com/photo.jpg', editable: false),
    );
    await tester.pump();

    expect(find.byType(LiquidPress), findsNothing);
    expect(find.byType(LiquidGlassLens), findsNothing);
    expect(find.byType(CachedUserAvatar), findsOneWidget);
  });
}
