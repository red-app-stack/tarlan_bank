import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show
        LiquidGlassBlurMethod,
        LiquidGlassConfiguration,
        LiquidGlassEngine,
        LiquidGlassLight,
        LiquidGlassShaders,
        LiquidGlassShape,
        LiquidGlassStyle;
import 'package:material_ui/material_ui.dart';

import 'package:tarlan_bank/core/theme/theme_extension.dart';

/// Fallback keep the notification accent in sync with AppColorsLight/Dark.
const Color fallbackNotificationColor = Color(0xFFC3D600);

/// Where the WHITE lobe of the rim sits, in DEGREES (liquid_glass_easy's unit).
/// 45° puts the light on the diagonal instead of a top/bottom band.
///
/// If the white lobe lands on the wrong corner on device, swap this value with
/// [diagonalGlassShadeAngle]: the pair always stays opposite.
const double diagonalGlassLightAngle = 45;

/// Where the DARK lobe sits: the far end of the same diagonal.
const double diagonalGlassShadeAngle = diagonalGlassLightAngle + 180;

/// How far each lobe wraps round the outline, 0..1. The package default for a
/// specular is 0.9, which lights almost the whole rim; ~0.4 keeps each lobe to
/// roughly its own half so white and dark read as an even split.
const double glassLobeSpread = 0.4;

/// How dark the shade lobe gets (the light's intensity; its colour is black).
const double glassShadeIntensity = 0.8;

/// Blur for floating chrome (top bar, bottom nav). It sits over content that
/// scrolls underneath, so it needs a little frost to stay legible. The guide
/// asks for 2-3; the style's tint carries the rest of the frost.
const double shellGlassBlur = 2.5;

/// Blur for glass that lives in the page body, inside the page's
/// `LiquidGlassBatch`. Only the mesh sits behind it, and a mesh is already
/// low-frequency, so a blur would change nothing you can see. Zero is the
/// cheapest setup in the efficiency guide: one shared read, no blur pass.
const double scrollGlassBlur = 0;

/// Gentle refraction for glass stacked on top of other glass (the nav capsule
/// over the nav bar). The default glass bend distorts the labels underneath;
/// these values keep only a slight lens edge. Both are tunable here.
const double capsuleGlassRefractionIndex = 1.0; // 1.02
const double capsuleGlassRefractionWidth = 0; // 10

/// Light, clear bend at the rim: 1.0 is no bending, 1.02 a clear lens edge.
const double glassRefractionIndex = 1.04;

/// How far in from the outline the bend reaches, in logical pixels.
const double glassRefractionWidth = 16;

/// One-time glass setup, called from `main()` before `runApp`.
///
/// * Skia and the web ship lite glass (frost, tint, lit rim: no shader, no
///   capture, no `LiquidGlassView` to maintain). Impeller, the default on
///   current Android and iOS, runs the full refracting lens.
/// * Blur runs inside the lens shader, in a batch and out of one, so a blurred
///   glass costs no backdrop pass of its own and a batch keeps its single read.
/// * The shaders compile before the first frame, so the first glass on screen
///   is already glass.
Future<void> initGlass() async {
  LiquidGlassEngine.liteGlassOnSkia = true;
  LiquidGlassConfiguration.batchBlurMethod = LiquidGlassBlurMethod.shader;
  LiquidGlassConfiguration.blurMethod = LiquidGlassBlurMethod.shader;
  try {
    await LiquidGlassShaders.ensureLoaded();
  } catch (error) {
    // A failed warm-up must not block boot: the first lens retries the load
    // and draws lite glass until it lands.
    debugPrint('Glass shader warm-up failed: $error');
  }
}

/// The glass look for a surface: [shape] and a fixed tint taken from the
/// theme's `primaryContainer` (or [accent]), with a white lobe at
/// [diagonalGlassLightAngle] and a dark lobe on the opposite end of the same
/// diagonal.
///
/// The tint is a plain colour and `adaptivity` is deliberately left off. With
/// adaptivity on, the glass re-samples the pixels behind it and flips its tint
/// as the background changes, which is exactly what must not happen to glass
/// that scrolls over the uneven mesh. Pass [blur] explicitly: [shellGlassBlur]
/// for chrome (the default), [scrollGlassBlur] for body glass.
/// * Pass [refractionIndex]/[refractionWidth] to tune how hard a lens bends
///   the pixels behind it. 1.0 and 0 mean no bend — useful for glass stacked on
///   top of other glass, where a strong lens would distort the labels below.
///   [magnification] and [dispersion] are exposed for the same reason.
LiquidGlassStyle themedGlassStyle(
  ThemeData theme, {
  required LiquidGlassShape shape,
  Color? accent,
  double blur = shellGlassBlur,
  double refractionIndex = glassRefractionIndex,
  double refractionWidth = glassRefractionWidth,
  double magnification = 1,
  double dispersion = 0,
  LiquidGlassLight specular = const LiquidGlassLight.specular(
    angle: diagonalGlassLightAngle,
    spread: .6,
    oppositeIntensity: 1,
    intensity: 3,
  ),
  LiquidGlassLight glow = const LiquidGlassLight.glow(
    angle: diagonalGlassShadeAngle,
    spread: .5,
    intensity: 1,
    oppositeIntensity: 0.5,
  ),
}) {
  return LiquidGlassStyle(
    shape: shape,
    color: accent ?? theme.colorScheme.primaryContainer,
    blur: blur,
    refractionIndex: refractionIndex,
    refractionWidth: refractionWidth,
    magnification: magnification,
    dispersion: dispersion,
    // White lobe: the specular, one arc only (the far side is left to the shade).
    specular: specular,
    // Dark lobe: the glow, painted black, one arc only, on the opposite end.
    glow: glow,
  );
}

/// The notification accent, read from the active theme with a safe fallback.
Color notificationColor(ThemeData theme) {
  final extra = theme.extension<Extra>();
  return extra?.accentContainer ??
      extra?.notifications ??
      fallbackNotificationColor;
}
