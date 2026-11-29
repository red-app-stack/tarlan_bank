import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart' show LiquidGlassShape;

import 'package:tarlan_bank/utils/themes/app_theme.dart';
import 'package:tarlan_bank/utils/themes/glass_settings.dart';

void main() {
  const shape = LiquidGlassShape.squircle(cornerRadius: 28);

  test('themed glass keeps the fixed lens bend by default', () {
    final style = themedGlassStyle(AppTheme.lightTheme, shape: shape);
    expect(style.refractionIndex, glassRefractionIndex);
    expect(style.refractionWidth, glassRefractionWidth);
    expect(style.magnification, 1);
    expect(style.dispersion, 0);
  });

  test('glass on glass can turn refraction and magnification off', () {
    final style = themedGlassStyle(
      AppTheme.lightTheme,
      shape: shape,
      refractionIndex: capsuleGlassRefractionIndex,
      refractionWidth: capsuleGlassRefractionWidth,
      magnification: 1,
      dispersion: 0,
    );
    expect(style.refractionIndex, capsuleGlassRefractionIndex);
    expect(style.refractionWidth, capsuleGlassRefractionWidth);
    // Only refraction was overridden; the tint/blur keep their defaults.
    expect(style.blur, shellGlassBlur);
    expect(style.color, AppTheme.lightTheme.colorScheme.primaryContainer);
  });
}
