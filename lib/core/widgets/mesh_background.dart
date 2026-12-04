// mesh_background.dart
//
// Layered 3D mesh-gradient background + the shared "backdrop" that glass
// surfaces sample.
//
// LAYERS (back to front)
//   0 far   opaque base glow            (barely moves, lags the most)
//   1 mid   translucent bloom           (moves more, zooms a little)
//   2 near  translucent rim + highlights (moves most, zooms most, lags least)
//
// WHAT MOVES THEM (each layer reacts at its own speed and with its own delay,
// which is what makes it read as depth):
//   * scrolling         -> layers slide UP by a fraction of the scroll.
//   * tab / place       -> layers slide LEFT/RIGHT with the page's position
//                          (home 0, qr 1, menu 2, profile -1 ...).
//   * route depth       -> layers zoom CLOSER when a page is stacked deeper,
//                          and glide back FURTHER when you go back.
//
// WHAT THEY LOOK LIKE
//   Every layer is a soft field of randomly placed light blobs, sampled into
//   a regular mesh (no folded triangles, no sharp highlights) and blended in
//   linear light for luminous gradients. A layout is data ([MeshLayout]):
//   seed 0 is the classic top-left glow, every other seed is a different
//   random composition. With `newLayoutPerPage` every page gets its own.
//
// INTEGRATION (copy-paste)
// ===========================================================================
//
// 1) routes.dart: how deep are we? (counts pushed pages too)
//
//      int pushedDepth(GoRouter router) {
//        var list = router.routerDelegate.currentConfiguration;
//        var n = 0;
//        while (list.isNotEmpty && list.last is ImperativeRouteMatch) {
//          n++;
//          list = (list.last as ImperativeRouteMatch).matches;
//        }
//        return n;
//      }
//
// 2) app_shell.dart: one rule table + three new arguments.
//
//      static const _meshPlaces = MeshPlaces(rules: {
//        // absolute: further LEFT than home (index 0)
//        '/profile': MeshPlaceRule(x: -1, depth: 1),
//        // relative: ONE RIGHT of whichever tab it was opened from
//        '/notifications': MeshPlaceRule(x: 1, relative: true, depth: 1),
//      });
//
//      int _pushed = 0;               // update where _currentLocation updates:
//      //   _pushed = pushedDepth(_router);   (in initState and _onRouteChanged)
//
//      return MeshBackground(
//        seed: 0,                                   // 0 = classic layout
//        pageKey: _currentLocation,                 // resets scroll per page
//        newLayoutPerPage: false,                   // true = new look per page
//        place: _meshPlaces.resolve(
//          location: _currentLocation,
//          tabIndex: selected,
//          pushed: _pushed,
//        ),
//        child: Scaffold(...),
//      );
//
//    Depth also counts path segments: "/transfers/phone" is one level deep,
//    "/home" is zero. Rules add `depth:` as a floor (overlays that are `go`ed
//    to instead of pushed still count as one deeper).
//
// 3) Scrolling needs no screen edits: every vertical scroll view under the
//    shell drives the parallax. For anything else:
//
//      NoMeshParallax(child: MyInnerList())              // opt a subtree out
//      context.meshBackdrop?.setScroll(pixels);          // push a value
//      context.meshBackdrop?.resetScroll();
//      final detach = context.meshBackdrop!
//          .attachScrollController(_scroll);             // mirror a controller
//      // ...and call detach() in dispose().
//
// 4) Tune the feel (optional):
//
//      MeshBackground(
//        parallaxStrength: 1.4,                          // 0 off, 1 default
//        layerStyles: const [ // far, mid, near
//          MeshLayerStyle(parallax: .07, maxShift: .05, lag: .55,
//                         sway: .05, swayMax: .10, depthZoom: .025),
//          MeshLayerStyle(parallax: .16, maxShift: .12, lag: .38, zoom: .05,
//                         sway: .11, swayMax: .24, depthZoom: .06),
//          MeshLayerStyle(parallax: .30, maxShift: .22, lag: .24, zoom: .10,
//                         sway: .20, swayMax: .42, depthZoom: .11),
//        ],
//      )
//
// 5) Pick / author a layout:
//
//      MeshBackground(seed: 17)                  // random composition #17
//      MeshBackground(layout: MeshLayout.classic) // the original look
//
// 6) A glass surface that samples the background (parallax included):
//
//      class _GlassPainter extends CustomPainter {
//        _GlassPainter(this.c, this.origin) : super(repaint: c.parallax);
//        final MeshBackdropController c;
//        final Offset origin; // panel position inside c.backgroundBox
//        @override
//        void paint(Canvas canvas, Size size) {
//          final bg = c.backgroundBox?.size;
//          if (bg == null) return;
//          canvas.save();
//          canvas.clipRect(Offset.zero & size);
//          canvas.translate(-origin.dx, -origin.dy);
//          c.paintBackdrop(canvas, bg, frosted: true);
//          canvas.restore();
//        }
//        @override
//        bool shouldRepaint(_GlassPainter old) => true;
//      }
//
// ===========================================================================
//
// Cost: layers live in their own RepaintBoundaries and are moved with a
// compositor Transform, so scrolling / tab changes never re-rasterise the
// meshes (they only rebuild while a color animation runs). One ticker runs
// ONLY while the layers are still catching up.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show Ticker, TickerProvider;
import 'package:material_ui/material_ui.dart';

/// Extra mesh drawn beyond each side of the screen (fraction of the width),
/// so layers can slide sideways without ever exposing an edge.
const double kMeshMargin = 0.90;

/// Extra mesh drawn BELOW the screen (fraction of the height). Layers only
/// ever shift up, so the top edge needs none; this covers the downward travel
/// and lets layouts place light beyond y = 1.
const double kMeshMarginY = 0.45;

// ---------------------------------------------------------------------------
// Palette
// ---------------------------------------------------------------------------

enum MeshRole {
  coreMint,
  coreMintAlt,
  midEmerald,
  midEmeraldAlt,
  deepForest,
  deepForestAlt,
  lime,
  teal,
  jade,
}

@immutable
class MeshPalette {
  const MeshPalette({
    required this.coreMint,
    required this.coreMintAlt,
    required this.midEmerald,
    required this.midEmeraldAlt,
    required this.deepForest,
    required this.deepForestAlt,
    required this.lime,
    required this.teal,
    required this.jade,
    required this.canvas,
    required this.canvasAlt,
  });

  final Color coreMint;
  final Color coreMintAlt;
  final Color midEmerald;
  final Color midEmeraldAlt;
  final Color deepForest;
  final Color deepForestAlt;
  final Color lime;
  final Color teal;
  final Color jade;
  final Color canvas;
  final Color canvasAlt;

  static const light = MeshPalette(
    coreMint: Color(0xFF7CE2C0),
    coreMintAlt: Color(0xFF03C689),
    midEmerald: Color(0xFF03C689),
    midEmeraldAlt: Color(0xFFAEEAD4),
    deepForest: Color(0xFFC2F1E1),
    deepForestAlt: Color(0xFFE6F7F1),
    lime: Color(0xFF9BE58A),
    teal: Color(0xFF3FD3C1),
    jade: Color(0xFF4FD39A),
    canvas: Color(0xFFFFFFFF),
    canvasAlt: Color(0xFFFFFFFF),
  );

  static const dark = MeshPalette(
    coreMint: Color(0xFF168564),
    coreMintAlt: Color(0xFF289675),
    midEmerald: Color(0xFF006038),
    midEmeraldAlt: Color(0xFF12694E),
    deepForest: Color(0xFF152C24),
    deepForestAlt: Color(0xFF0C2A21),
    lime: Color(0xFF2E7D3B),
    teal: Color(0xFF0E7E78),
    jade: Color(0xFF1B7F5A),
    canvas: Color(0xFF0A1310),
    canvasAlt: Color(0xFF0A1310),
  );

  Color colorFor(MeshRole role) => switch (role) {
    MeshRole.coreMint => coreMint,
    MeshRole.coreMintAlt => coreMintAlt,
    MeshRole.midEmerald => midEmerald,
    MeshRole.midEmeraldAlt => midEmeraldAlt,
    MeshRole.deepForest => deepForest,
    MeshRole.deepForestAlt => deepForestAlt,
    MeshRole.lime => lime,
    MeshRole.teal => teal,
    MeshRole.jade => jade,
  };

  MeshPalette themed(ColorScheme cs, {double accentMix = 0.0}) {
    Color a(Color c, double m) => Color.lerp(c, cs.primary, m)!;
    return MeshPalette(
      coreMint: a(coreMint, accentMix),
      coreMintAlt: a(coreMintAlt, accentMix),
      midEmerald: a(midEmerald, accentMix * 0.8),
      midEmeraldAlt: a(midEmeraldAlt, accentMix * 0.8),
      deepForest: a(deepForest, accentMix * 0.3),
      deepForestAlt: a(deepForestAlt, accentMix * 0.3),
      lime: a(lime, accentMix * 0.7),
      teal: a(teal, accentMix * 0.7),
      jade: a(jade, accentMix * 0.7),
      canvas: cs.surface,
      canvasAlt: cs.surfaceContainerLow,
    );
  }
}

Color _shadeColor(Color c, double hueDeltaDeg, double toneDelta) {
  if (hueDeltaDeg == 0 && toneDelta == 0) return c;
  final hsl = HSLColor.fromColor(c);
  final hue = (hsl.hue + hueDeltaDeg).clamp(105.0, 195.0);
  final lightness = (hsl.lightness + toneDelta).clamp(0.0, 1.0);
  return hsl.withHue(hue).withLightness(lightness).toColor();
}
// ---------------------------------------------------------------------------
// Layout: the random composition of every layer
// ---------------------------------------------------------------------------

/// One soft light. Coordinates are in screen units (0..1 across the visible
/// width / height); blobs may sit outside 0..1 in x, or past 1 in y, so
/// sliding the layers reveals new light instead of a flat edge.
@immutable
class MeshBlob {
  const MeshBlob({
    required this.x,
    required this.y,
    required this.radius,
    required this.stretch,
    required this.angle,
    required this.role,
    required this.strength,
    this.hue = 0,
    this.tone = 0,
    this.wobble = 0,
    this.freq = 1.6,
    this.phase = 0,
  });

  final double x;
  final double y;
  final double radius;
  final double stretch;
  final double angle;
  final MeshRole role;
  final double strength;
  final double hue;
  final double tone;
  final double wobble;
  final double freq;
  final double phase;
}

extension MeshLayoutCopy on MeshLayout {
  /// Returns a new layout with all blob `y` positions shifted up toward the
  /// top of the screen by [deltaY] (clamped at 0.0).
  MeshLayout withLoweredY(double deltaY) {
    final shift = deltaY.abs();
    return MeshLayout.custom([
      for (final layer in layers)
        [
          for (final b in layer)
            MeshBlob(
              x: b.x,
              y: (b.y - shift).clamp(0.0, double.infinity),
              radius: b.radius,
              stretch: b.stretch,
              angle: b.angle,
              role: b.role,
              strength: b.strength,
            ),
        ],
    ]);
  }
}

@immutable
class MeshLayout {
  const MeshLayout._(this.id, this.layers);

  MeshLayout.custom(this.layers) : id = Object(), assert(layers.length == 3);

  final Object id;
  final List<List<MeshBlob>> layers;

  static MeshBlob _b(
    double x,
    double y,
    double r,
    double stretch,
    double angle,
    MeshRole role,
    double s, {
    double hue = 0,
    double tone = 0,
    double wobble = 0,
    double freq = 1.6,
    double phase = 0,
  }) => MeshBlob(
    x: x,
    y: y,
    radius: r * 0.78,
    stretch: stretch,
    angle: angle,
    role: role,
    strength: s,
    hue: hue,
    tone: tone,
    wobble: wobble,
    freq: freq,
    phase: phase,
  );

  static final MeshLayout classic = MeshLayout._('classic', [
    [
      _b(-0.02, 0.20, 0.11, 5.0, 0, MeshRole.midEmerald, 1.1),
      _b(0.22, 0.08, 0.30, 2.4, 0, MeshRole.coreMint, 1.0),
      _b(0.12, 0.05, 0.22, 2.2, 0, MeshRole.coreMintAlt, 0.8),
      _b(0.42, 0.22, 0.42, 2.2, 0, MeshRole.midEmeraldAlt, 0.55),
      _b(0.95, 0.06, 0.30, 3.0, 0, MeshRole.deepForest, 0.75),
      _b(0.20, 0.40, 0.38, 2.0, 0, MeshRole.deepForestAlt, 0.5),
    ],
    [
      _b(0.30, 0.14, 0.30, 2.2, 0, MeshRole.coreMint, 0.55),
      _b(0.55, 0.26, 0.30, 2.4, 0, MeshRole.midEmeraldAlt, 0.35),
      _b(0.10, 0.30, 0.20, 3.0, 0, MeshRole.coreMintAlt, 0.20),
    ],
    [
      _b(0.0, 0.28, 0.10, 4.5, 0, MeshRole.midEmerald, 0.40),
      _b(0.20, 0.20, 0.14, 2.8, 0, MeshRole.midEmeraldAlt, 0.30),
      _b(0.62, 0.34, 0.16, 2.6, 0, MeshRole.deepForest, 0.14),
    ],
  ]);

  factory MeshLayout.forSeed(int seed) =>
      seed == 0 ? classic : MeshLayout.random(seed);

  factory MeshLayout.random(int seed) {
    final r = math.Random((seed * 2654435761 + 12345) & 0x7fffffff);
    double rr(double a, double b) => a + (b - a) * r.nextDouble();
    double j(double a) => rr(-a, a);
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];

    final arch = r.nextInt(6);
    final fx = switch (arch) {
      0 => rr(.10, .35),
      1 => rr(.65, .90),
      2 => rr(.35, .65),
      3 => rr(.10, .30),
      4 => rr(.20, .80),
      _ => rr(.15, .85),
    };
    final fy = switch (arch) {
      0 => rr(.04, .14),
      1 => rr(.04, .14),
      2 => rr(.02, .10),
      3 => rr(.20, .40),
      4 => rr(.08, .22),
      _ => rr(.60, .82),
    };
    final fade = arch == 5 ? 0.75 : 1.0;
    final left = fx < 0.5;
    final edge = left ? -0.02 : 1.02;
    final sgn = left ? 1.0 : -1.0;
    final outside = left ? 1.28 : -0.28;
    final mood = rr(-14, 16);

    final accs = <MeshRole>[MeshRole.teal, MeshRole.lime, MeshRole.jade]
      ..shuffle(r);
    final accA = accs[0];
    final accB = accs[1];

    MeshBlob bw(
      double x,
      double y,
      double rad,
      double st,
      double ang,
      MeshRole role,
      double s, {
      double moodExtra = 0,
    }) => _b(
      x,
      y,
      rad,
      st,
      ang,
      role,
      s,
      hue: mood + j(9) + moodExtra,
      tone: j(.04),
      wobble: rr(.08, .32),
      freq: rr(1.2, 2.8),
      phase: rr(0, math.pi * 2),
    );

    final base = <MeshBlob>[
      bw(
        fx + j(.06),
        fy + j(.04),
        rr(.22, .34),
        rr(1.8, 3.0),
        j(.5),
        MeshRole.coreMint,
        rr(.9, 1.1) * fade,
      ),
      bw(
        fx + j(.12),
        fy + j(.06),
        rr(.14, .24),
        rr(1.6, 2.6),
        j(.6),
        r.nextDouble() < .6 ? MeshRole.coreMintAlt : accA,
        rr(.55, .9) * fade,
      ),
      bw(
        edge,
        fy + rr(.04, .22),
        rr(.11, .18),
        rr(3.0, 5.0),
        j(.15),
        r.nextDouble() < .6 ? MeshRole.midEmerald : MeshRole.jade,
        rr(.6, .9) * fade,
      ),
      bw(
        fx + sgn * rr(.1, .3),
        fy + rr(.08, .2),
        rr(.34, .5),
        rr(1.8, 2.6),
        j(.5),
        r.nextDouble() < .7 ? MeshRole.midEmeraldAlt : accB,
        rr(.4, .6) * fade,
      ),
      bw(
        1 - fx + j(.15),
        rr(0, .3),
        rr(.25, .36),
        rr(2.2, 3.4),
        j(.4),
        MeshRole.deepForest,
        rr(.5, .8),
      ),
      bw(
        fx + j(.1),
        fy + rr(.25, .4),
        rr(.32, .44),
        rr(1.6, 2.4),
        j(.3),
        MeshRole.deepForestAlt,
        rr(.4, .6),
      ),
      bw(
        outside + j(.1),
        rr(.05, .45),
        rr(.2, .3),
        rr(2, 3.2),
        j(.3),
        r.nextDouble() < .5 ? MeshRole.coreMintAlt : accA,
        rr(.3, .5) * fade,
      ),
    ];
    if (r.nextDouble() < .35) {
      base.add(
        bw(
          rr(.1, .9),
          rr(.05, .35),
          rr(.14, .22),
          rr(1.6, 2.6),
          j(.5),
          pick([MeshRole.coreMint, accB, accA]),
          rr(.4, .7) * fade,
        ),
      );
    }

    final mid = <MeshBlob>[
      bw(
        fx + j(.18),
        fy + rr(.04, .12),
        rr(.22, .34),
        rr(1.8, 2.8),
        j(.5),
        MeshRole.coreMint,
        rr(.35, .6) * fade,
      ),
      bw(
        fx + sgn * rr(.15, .35),
        fy + rr(.1, .2),
        rr(.22, .34),
        rr(1.8, 2.8),
        j(.5),
        r.nextDouble() < .6 ? MeshRole.midEmeraldAlt : accB,
        rr(.25, .45) * fade,
      ),
      bw(
        fx + j(.25),
        fy + rr(.15, .3),
        rr(.14, .24),
        rr(2, 3.4),
        j(.6),
        r.nextDouble() < .5 ? MeshRole.coreMintAlt : accA,
        rr(.12, .28) * fade,
      ),
      bw(
        outside + j(.08),
        rr(.1, .5),
        rr(.2, .3),
        rr(2, 3),
        j(.3),
        r.nextDouble() < .5 ? MeshRole.coreMint : accB,
        rr(.25, .45) * fade,
      ),
    ];

    final near = <MeshBlob>[
      bw(
        edge + sgn * rr(0, .04),
        fy + rr(.08, .28),
        rr(.09, .14),
        rr(3.0, 5.0),
        j(.15),
        r.nextDouble() < .6 ? MeshRole.midEmerald : MeshRole.jade,
        rr(.22, .36) * fade,
      ),
      bw(
        fx + sgn * rr(.1, .3),
        fy + rr(.04, .18),
        rr(.10, .18),
        rr(2, 3.2),
        j(.5),
        r.nextDouble() < .5 ? MeshRole.midEmeraldAlt : accA,
        rr(.2, .38) * fade,
      ),
      bw(
        1 - fx + j(.2),
        fy + rr(.1, .3),
        rr(.12, .2),
        rr(2, 3.2),
        j(.4),
        MeshRole.deepForest,
        rr(.1, .2),
      ),
    ];
    if (r.nextDouble() < .5) {
      near.add(
        bw(
          rr(-.2, 1.2),
          rr(.1, .5),
          rr(.06, .1),
          rr(2, 4),
          j(.6),
          pick([MeshRole.coreMintAlt, accB, accA]),
          rr(.12, .22) * fade,
        ),
      );
    }

    return MeshLayout._(seed, [base, mid, near]);
  }

  @override
  bool operator ==(Object other) => other is MeshLayout && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
// ---------------------------------------------------------------------------
// Grid: a layout sampled into control points
// ---------------------------------------------------------------------------

/// A regular grid of control points with one color each. One [MeshSpec]
/// describes ONE depth layer. Because the grid never deforms, nothing can
/// fold; only the colors differ between layouts, so layouts morph smoothly.
@immutable
class MeshSpec {
  const MeshSpec({
    required this.cols,
    required this.rows,
    required this.points,
    required this.colors,
  }) : assert(points.length == cols * rows),
       assert(colors.length == cols * rows);

  // Blobs are sampled at every rendered vertex (no interpolation between
  // coarse control points), so cell corners never show through the blur.
  static const int gridCols = 37;
  static const int gridRows = 49;

  final int cols;
  final int rows;

  /// Unit coordinates of the EXTENDED mesh (x 0..1 spans the visible width
  /// plus [kMeshMargin] on each side; y 0..1 is the screen height plus
  /// [kMeshMarginY] below).
  final List<Offset> points;
  final List<Color> colors;

  static (double, double, double) _toLinear(Color c) => (
    math.pow(c.r, 2.2).toDouble(),
    math.pow(c.g, 2.2).toDouble(),
    math.pow(c.b, 2.2).toDouble(),
  );

  static double _toSrgb(double v) =>
      math.pow(v.clamp(0.0, 1.0), 1 / 2.2).toDouble();

  /// Samples [blobs] on the grid. Light is mixed in LINEAR space (glows stay
  /// luminous instead of going muddy). [opaque] = the base layer: blended onto
  /// the canvas color; otherwise the result keeps its own alpha.
  factory MeshSpec.fromBlobs(
    List<MeshBlob> blobs,
    MeshPalette p, {
    required bool opaque,
    double intensity = 1.0,
  }) {
    const gain = 1.35; // how fast overlapping light saturates
    const aspect = 0.40; // pixel width / height of a typical phone screen
    final k = intensity.clamp(0.0, 1.0);
    final lin = [
      for (final b in blobs)
        _toLinear(_shadeColor(p.colorFor(b.role), b.hue, b.tone)),
    ];
    final cosA = [for (final b in blobs) math.cos(b.angle)];
    final sinA = [for (final b in blobs) math.sin(b.angle)];
    final canvas = _toLinear(p.canvas);

    final points = <Offset>[];
    final colors = <Color>[];
    for (var j = 0; j < gridRows; j++) {
      // Denser rows near the top, where the light lives.
      final y =
          math.pow(j / (gridRows - 1), 1.3).toDouble() * (1 + kMeshMarginY);
      for (var i = 0; i < gridCols; i++) {
        final xe = i / (gridCols - 1);
        final x = -kMeshMargin + xe * (1 + 2 * kMeshMargin);
        var a = 0.0, r = 0.0, g = 0.0, b = 0.0;
        for (var n = 0; n < blobs.length; n++) {
          final bl = blobs[n];
          final dx = x - bl.x;
          final dy = y - bl.y;
          final u = dx * cosA[n] + dy * sinA[n];
          final v = -dx * sinA[n] + dy * cosA[n];
          final rx = bl.radius * bl.stretch;
          final ry = bl.radius * bl.stretch * 0.34 * aspect;
          var nu = u / rx;
          var nv = v / ry;
          if (bl.wobble != 0) {
            final wu = nu + bl.wobble * math.sin(bl.freq * nv + bl.phase);
            final wv =
                nv + bl.wobble * 0.7 * math.sin(bl.freq * nu + bl.phase * 1.3);
            nu = wu;
            nv = wv;
          }
          final d2 = nu * nu + nv * nv;
          if (d2 > 40) continue;
          final w = bl.strength * math.exp(-d2);
          a += w;
          r += w * lin[n].$1;
          g += w * lin[n].$2;
          b += w * lin[n].$3;
        }
        points.add(Offset(xe, y));

        double ar, ag, ab, alpha;
        if (a < 1e-9) {
          final f = lin.isEmpty ? canvas : lin.first;
          (ar, ag, ab) = f;
          alpha = 0;
        } else {
          ar = r / a;
          ag = g / a;
          ab = b / a;
          alpha = (1 - math.exp(-gain * a)) * k;
        }
        if (opaque) {
          colors.add(
            Color.from(
              alpha: 1,
              red: _toSrgb(canvas.$1 * (1 - alpha) + ar * alpha),
              green: _toSrgb(canvas.$2 * (1 - alpha) + ag * alpha),
              blue: _toSrgb(canvas.$3 * (1 - alpha) + ab * alpha),
            ),
          );
        } else {
          colors.add(
            Color.from(
              alpha: alpha,
              red: _toSrgb(ar),
              green: _toSrgb(ag),
              blue: _toSrgb(ab),
            ),
          );
        }
      }
    }
    return MeshSpec(
      cols: gridCols,
      rows: gridRows,
      points: points,
      colors: colors,
    );
  }

  /// Same points, one flat color. Used as the "before" state of the open
  /// animation so the glow fades in.
  factory MeshSpec.flat(MeshSpec like, Color color) => MeshSpec(
    cols: like.cols,
    rows: like.rows,
    points: like.points,
    colors: List<Color>.filled(like.colors.length, color),
  );

  /// Same points and hues, fully transparent: the "before" state of the
  /// translucent layers (no dark fringe while they fade in).
  factory MeshSpec.faded(MeshSpec like) => MeshSpec(
    cols: like.cols,
    rows: like.rows,
    points: like.points,
    colors: [for (final c in like.colors) c.withValues(alpha: 0)],
  );

  static MeshSpec lerp(MeshSpec a, MeshSpec b, double t) {
    assert(a.cols == b.cols && a.rows == b.rows);
    return MeshSpec(
      cols: a.cols,
      rows: a.rows,
      points: a.points,
      colors: [
        for (var i = 0; i < a.colors.length; i++)
          Color.lerp(a.colors[i], b.colors[i], t)!,
      ],
    );
  }
}

/// All depth layers of the background, back (0) to front (2).
@immutable
class MeshStack {
  const MeshStack(this.layers) : assert(layers.length == layerCount);

  static const int layerCount = 3;

  final List<MeshSpec> layers;

  factory MeshStack.fromLayout(
    ColorScheme cs,
    MeshLayout layout, {
    MeshPalette? palette,
    double accentMix = 0.0,
    double intensity = 1.0,
  }) {
    final dark = cs.brightness == Brightness.dark;
    final p = (palette ?? (dark ? MeshPalette.dark : MeshPalette.light)).themed(
      cs,
      accentMix: accentMix,
    );
    return MeshStack([
      for (var i = 0; i < layerCount; i++)
        MeshSpec.fromBlobs(
          layout.layers[i],
          p,
          opaque: i == 0,
          intensity: intensity,
        ),
    ]);
  }

  /// Start state of the open animation: plain surface, glow layers invisible.
  factory MeshStack.hidden(MeshStack like, Color surface) => MeshStack([
    MeshSpec.flat(like.layers[0], surface),
    MeshSpec.faded(like.layers[1]),
    MeshSpec.faded(like.layers[2]),
  ]);

  static MeshStack lerp(MeshStack a, MeshStack b, double t) => MeshStack([
    for (var i = 0; i < layerCount; i++)
      MeshSpec.lerp(a.layers[i], b.layers[i], t),
  ]);
}

// ---------------------------------------------------------------------------
// Place: where the current page sits (left/right) and how deep (closer)
// ---------------------------------------------------------------------------

/// Position of the current page: [x] is horizontal (tab index; negative =
/// left of home), [depth] is how many levels deep the page is stacked.
@immutable
class MeshPlace {
  const MeshPlace({this.x = 0, this.depth = 0});

  final double x;
  final double depth;

  @override
  bool operator ==(Object other) =>
      other is MeshPlace && other.x == x && other.depth == depth;

  @override
  int get hashCode => Object.hash(x, depth);
}

/// Where a route sits. [relative] adds [x] to the active tab's index instead
/// of replacing it; [depth] is a floor for routes that count as stacked.
@immutable
class MeshPlaceRule {
  const MeshPlaceRule({required this.x, this.relative = false, this.depth = 0});

  final double x;
  final bool relative;
  final int depth;
}

/// Route-prefix -> [MeshPlaceRule]. Routes without a rule sit at the active
/// tab's index, at their natural depth.
@immutable
class MeshPlaces {
  const MeshPlaces({this.rules = const {}});

  final Map<String, MeshPlaceRule> rules;

  /// Levels deep: path segments beyond the first, plus pushed pages.
  static int depthOf(String path, {int pushed = 0}) {
    final segments = path.split('/').where((s) => s.isNotEmpty).length;
    return math.max(0, segments - 1) + pushed;
  }

  MeshPlace resolve({
    required String location,
    required int tabIndex,
    int pushed = 0,
  }) {
    final path = Uri.tryParse(location)?.path ?? location;
    String? bestKey;
    for (final key in rules.keys) {
      final hit = path == key || path.startsWith('$key/');
      if (hit && (bestKey == null || key.length > bestKey.length)) {
        bestKey = key;
      }
    }
    final rule = bestKey == null ? null : rules[bestKey];
    final x = rule == null
        ? tabIndex.toDouble()
        : (rule.relative ? tabIndex + rule.x : rule.x);
    final depth = math.max(depthOf(path, pushed: pushed), rule?.depth ?? 0);
    return MeshPlace(x: x, depth: depth.toDouble());
  }
}

// ---------------------------------------------------------------------------
// Parallax tuning
// ---------------------------------------------------------------------------

/// How one depth layer reacts. Deeper layers: smaller factors, larger lag.
@immutable
class MeshLayerStyle {
  const MeshLayerStyle({
    required this.parallax,
    required this.maxShift,
    required this.lag,
    this.zoom = 0,
    this.sway = 0,
    this.swayMax = 0,
    this.depthZoom = 0,
  });

  /// Layer pixels moved per content pixel scrolled (content itself = 1.0).
  final double parallax;

  /// Hard vertical travel limit (fraction of height); eased, never a stop.
  final double maxShift;

  /// Seconds to catch up (time constant). Place changes use 1.6x this.
  final double lag;

  /// Extra scale at full scroll travel.
  final double zoom;

  /// Horizontal travel per place unit (fraction of width). Moving to the
  /// next tab slides the layer this far in the opposite direction.
  final double sway;

  /// Hard horizontal travel limit (fraction of width). Must stay below
  /// [kMeshMargin].
  final double swayMax;

  /// Extra scale per level of route depth ("closer" when stacked deeper).
  final double depthZoom;

  /// far, mid, near.
  static const defaults = <MeshLayerStyle>[
    MeshLayerStyle(
      parallax: 0.07,
      maxShift: 0.05,
      lag: 0.55,
      sway: 0.05,
      swayMax: 0.10,
      depthZoom: 0.025,
    ),
    MeshLayerStyle(
      parallax: 0.16,
      maxShift: 0.12,
      lag: 0.38,
      zoom: 0.05,
      sway: 0.11,
      swayMax: 0.24,
      depthZoom: 0.06,
    ),
    MeshLayerStyle(
      parallax: 0.30,
      maxShift: 0.22,
      lag: 0.24,
      zoom: 0.10,
      sway: 0.20,
      swayMax: 0.42,
      depthZoom: 0.11,
    ),
  ];
}

// ---------------------------------------------------------------------------
// Controller: vertex buffers, color animation and parallax state
// ---------------------------------------------------------------------------

class MeshBackdropController extends ChangeNotifier {
  MeshBackdropController({
    required TickerProvider vsync,
    required MeshStack initial,
    required this.backgroundKey,
    Duration duration = const Duration(milliseconds: 1100),
    this.curve = Curves.easeInOutCubic,
    this.frostSaturation = 1.25,
    this.layerStyles = MeshLayerStyle.defaults,
    this.parallaxEnabled = true,
    this.parallaxStrength = 1.0,
    this.anchor = const Offset(0.5, 0.3),
  }) : assert(layerStyles.length == MeshStack.layerCount),
       _from = initial,
       _to = initial,
       _current = initial {
    _anim = AnimationController(vsync: vsync, duration: duration)
      ..addListener(_onTick);
    _ticker = vsync.createTicker(_onFrame);
    _rebuild(initial);
  }

  /// Key of the RenderBox that holds the layers; glass surfaces measure their
  /// position against it.
  final GlobalKey backgroundKey;
  final Curve curve;

  /// Glass copies of the mesh are a touch more saturated and lighter, which is
  /// what makes the glass read as glass over a flat-ish surface color.
  final double frostSaturation;

  final List<MeshLayerStyle> layerStyles;

  /// Off under "reduce motion". Layers then stay put.
  bool parallaxEnabled;

  /// Global multiplier for the whole effect (0 = off, 1 = default).
  double parallaxStrength;

  /// Screen point (0..1) layers zoom toward / away from.
  final Offset anchor;

  static const int _subdiv =
      1; // grid is already dense: sample, do not interpolate
  static const double _placeLag = 1.6; // place changes are slower than scroll
  static final Paint _paint = Paint();

  late final AnimationController _anim;
  late final Ticker _ticker;
  late List<ui.Vertices> _plain;
  late List<ui.Vertices> _frosted;
  Uint16List? _indicesCache;
  MeshStack _from;
  MeshStack _to;
  MeshStack _current;

  // -- parallax state --------------------------------------------------------

  final _ParallaxNotifier _parallax = _ParallaxNotifier();
  final List<double> _pos = List<double>.filled(MeshStack.layerCount, 0);
  final List<double> _posX = List<double>.filled(MeshStack.layerCount, 0);
  final List<double> _posD = List<double>.filled(MeshStack.layerCount, 0);
  double _target = 0;
  double _targetX = 0;
  double _targetD = 0;
  Duration _lastFrame = Duration.zero;

  /// Fires on every parallax frame. Listen to this (not to the controller) to
  /// repaint things that sample the backdrop while the page moves.
  Listenable get parallax => _parallax;

  /// Scroll distance (px) the layers are heading to.
  double get scrollTarget => _target;

  /// Tell the background how far the current page is scrolled. Negative
  /// values (iOS overscroll) are treated as 0.
  void setScroll(double pixels) {
    if (!parallaxEnabled) return;
    final next = pixels.isFinite ? math.max(0.0, pixels) : 0.0;
    if ((next - _target).abs() < 0.01) return;
    _target = next;
    _startTicker();
  }

  /// Layers glide back to rest (new page, tab switch...).
  void resetScroll() => setScroll(0);

  /// Where the current page sits. Layers glide there (sideways for [x],
  /// closer / further for [depth]). Pass `animate: false` for the first one.
  void setPlace(MeshPlace place, {bool animate = true}) {
    _targetX = place.x;
    _targetD = math.max(0.0, place.depth);
    if (!animate || !parallaxEnabled) {
      for (var i = 0; i < _posX.length; i++) {
        _posX[i] = _targetX;
        _posD[i] = _targetD;
      }
      _parallax.ping();
      return;
    }
    _startTicker();
  }

  /// Mirrors a [ScrollController] into the background. Returns a function
  /// that detaches it (call it in dispose()). Use this for scrollables that
  /// do not bubble ScrollNotifications to the MeshBackground.
  VoidCallback attachScrollController(ScrollController controller) {
    void listener() {
      if (controller.hasClients) setScroll(controller.offset);
    }

    controller.addListener(listener);
    listener();
    return () => controller.removeListener(listener);
  }

  void _startTicker() {
    if (_ticker.isActive) return;
    _lastFrame = Duration.zero;
    _ticker.start();
  }

  void _onFrame(Duration elapsed) {
    var dt = (elapsed - _lastFrame).inMicroseconds / 1e6;
    _lastFrame = elapsed;
    dt = dt.clamp(1 / 120, 0.05).toDouble();
    var settled = true;
    for (var i = 0; i < _pos.length; i++) {
      final lag = layerStyles[i].lag;
      // Per-layer exponential catch-up: deeper layers trail further behind.
      final k = 1 - math.exp(-dt / lag);
      final kp = 1 - math.exp(-dt / (lag * _placeLag));

      _pos[i] += (_target - _pos[i]) * k;
      if ((_target - _pos[i]).abs() < 0.15) {
        _pos[i] = _target;
      } else {
        settled = false;
      }

      _posX[i] += (_targetX - _posX[i]) * kp;
      if ((_targetX - _posX[i]).abs() < 0.002) {
        _posX[i] = _targetX;
      } else {
        settled = false;
      }

      _posD[i] += (_targetD - _posD[i]) * kp;
      if ((_targetD - _posD[i]).abs() < 0.002) {
        _posD[i] = _targetD;
      } else {
        settled = false;
      }
    }
    _parallax.ping();
    if (settled) _ticker.stop();
  }

  static double _softCap(double x) {
    // tanh(x): smooth 0..1 saturation, sign-preserving.
    final e = math.exp(-2 * x.abs());
    final v = (1 - e) / (1 + e);
    return x < 0 ? -v : v;
  }

  /// Vertical shift (<= 0) of [layer] for a viewport of [height].
  double layerShift(int layer, double height) {
    if (!parallaxEnabled) return 0;
    final s = layerStyles[layer];
    final cap = s.maxShift * height * parallaxStrength;
    if (cap <= 0) return 0;
    final raw = _pos[layer] * s.parallax * parallaxStrength;
    return -cap * _softCap(raw / cap);
  }

  /// Horizontal shift of [layer] for a viewport of [width]. Moving to a page
  /// further right (larger x) slides the layer left, and vice versa.
  double layerSway(int layer, double width) {
    if (!parallaxEnabled) return 0;
    final s = layerStyles[layer];
    final cap =
        math.min(s.swayMax, kMeshMargin * 0.95) * width * parallaxStrength;
    if (cap <= 0) return 0;
    final raw = _posX[layer] * s.sway * width * parallaxStrength;
    return -cap * _softCap(raw / cap);
  }

  /// Scroll zoom (>= 1) of [layer].
  double layerScale(int layer, double height) {
    if (!parallaxEnabled) return 1;
    final s = layerStyles[layer];
    if (s.zoom == 0) return 1;
    final cap = s.maxShift * height * parallaxStrength;
    if (cap <= 0) return 1;
    final raw = _pos[layer] * s.parallax * parallaxStrength;
    return 1 + s.zoom * parallaxStrength * _softCap(raw / cap).abs();
  }

  /// Depth zoom (>= 1) of [layer]: deeper stack = closer.
  double layerDepthScale(int layer) {
    if (!parallaxEnabled) return 1;
    final s = layerStyles[layer];
    final depth = _posD[layer].clamp(0.0, 4.0).toDouble();
    return 1 + s.depthZoom * depth * parallaxStrength;
  }

  /// Layer transform in viewport pixels: scale about [anchor], then shift.
  Matrix4 layerMatrix(int layer, Size size) {
    if (!parallaxEnabled) return Matrix4.identity();
    final w = size.width;
    final h = size.height;
    final s = layerScale(layer, h) * layerDepthScale(layer);
    final ax = anchor.dx * w;
    final ay = anchor.dy * h;
    return Matrix4.translationValues(
          layerSway(layer, w) + ax,
          layerShift(layer, h) + ay,
          0,
        ) *
        Matrix4.diagonal3Values(s, s, 1) *
        Matrix4.translationValues(-ax, -ay, 0);
  }

  // -- mesh color state ------------------------------------------------------

  /// Exact base mesh (layer 0). Kept for compatibility.
  ui.Vertices get vertices => _plain[0];

  /// Frosted base mesh (layer 0). Kept for compatibility.
  ui.Vertices get frostedVertices => _frosted[0];

  ui.Vertices layerVertices(int layer) => _plain[layer];

  /// Bottom-of-page color: what shows if a layer ever moves off the screen.
  Color get canvasColor => _current.layers[0].colors.last;

  bool get isAnimating => _anim.isAnimating;

  RenderBox? get backgroundBox {
    final ro = backgroundKey.currentContext?.findRenderObject();
    if (ro is RenderBox && ro.attached && ro.hasSize) return ro;
    return null;
  }

  /// Draws exactly what the background shows right now: canvas, then every
  /// layer with its current parallax. [size] is the viewport size (the
  /// background box). Offset [canvas] to the glass surface's position first.
  void paintBackdrop(Canvas canvas, Size size, {bool frosted = false}) {
    canvas.drawRect(Offset.zero & size, Paint()..color = canvasColor);
    for (var i = 0; i < MeshStack.layerCount; i++) {
      canvas.save();
      canvas.transform(layerMatrix(i, size).storage);
      canvas.translate(-kMeshMargin * size.width, 0);
      // vertices live in the unit space of the EXTENDED layer
      canvas.scale(
        size.width * (1 + 2 * kMeshMargin),
        size.height * (1 + kMeshMarginY),
      );
      canvas.drawVertices(
        frosted ? _frosted[i] : _plain[i],
        BlendMode.dst, // vertex colors only, ignore the paint
        _paint,
      );
      canvas.restore();
    }
  }

  void jumpTo(MeshStack stack) {
    _anim.stop();
    _from = _to = _current = stack;
    _swap(stack);
  }

  void animateTo(MeshStack target, {Duration? duration}) {
    _from = _current;
    _to = target;
    if (duration != null) _anim.duration = duration;
    _anim.forward(from: 0);
  }

  void _onTick() {
    _current = MeshStack.lerp(_from, _to, curve.transform(_anim.value));
    _swap(_current);
  }

  void _rebuild(MeshStack stack) {
    final plain = <ui.Vertices>[];
    final frosted = <ui.Vertices>[];
    for (final spec in stack.layers) {
      final built = _build(spec);
      plain.add(built.plain);
      frosted.add(built.frosted);
    }
    _plain = plain;
    _frosted = frosted;
  }

  void _swap(MeshStack stack) {
    final oldPlain = _plain;
    final oldFrosted = _frosted;
    _rebuild(stack);
    notifyListeners();
    for (final v in oldPlain) {
      v.dispose();
    }
    for (final v in oldFrosted) {
      v.dispose();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _ticker.dispose();
    _parallax.dispose();
    for (final v in _plain) {
      v.dispose();
    }
    for (final v in _frosted) {
      v.dispose();
    }
    super.dispose();
  }

  // -- geometry --------------------------------------------------------------

  Uint16List _indicesFor(int cols, int rows) {
    final cached = _indicesCache;
    if (cached != null) return cached;
    final vx = (cols - 1) * _subdiv + 1;
    final vy = (rows - 1) * _subdiv + 1;
    final out = Uint16List((vx - 1) * (vy - 1) * 6);
    var n = 0;
    for (var j = 0; j < vy - 1; j++) {
      for (var i = 0; i < vx - 1; i++) {
        final a = j * vx + i;
        final b = a + 1;
        final c = a + vx;
        final d = c + 1;
        out[n++] = a;
        out[n++] = b;
        out[n++] = c;
        out[n++] = b;
        out[n++] = d;
        out[n++] = c;
      }
    }
    return _indicesCache = out;
  }

  // C2-continuous ease: no visible creases where cells meet.
  static double _quint(double t) => t * t * t * (t * (t * 6 - 15) + 10);

  ({ui.Vertices plain, ui.Vertices frosted}) _build(MeshSpec s) {
    final cols = s.cols;
    final rows = s.rows;
    final vx = (cols - 1) * _subdiv + 1;
    final vy = (rows - 1) * _subdiv + 1;
    final count = vx * vy;
    final pos = Float32List(count * 2);
    final plain = Int32List(count);
    final frost = Int32List(count);
    final indices = _indicesFor(cols, rows);

    var k = 0;
    for (var j = 0; j < vy; j++) {
      final cy = math.min(j ~/ _subdiv, rows - 2);
      final v = (j - cy * _subdiv) / _subdiv;
      final sv = _quint(v);
      for (var i = 0; i < vx; i++) {
        final cx = math.min(i ~/ _subdiv, cols - 2);
        final u = (i - cx * _subdiv) / _subdiv;
        final su = _quint(u);

        final i00 = cy * cols + cx;
        final i10 = i00 + 1;
        final i01 = i00 + cols;
        final i11 = i01 + 1;

        final top = Offset.lerp(s.points[i00], s.points[i10], u)!;
        final bot = Offset.lerp(s.points[i01], s.points[i11], u)!;
        final p = Offset.lerp(top, bot, v)!;
        pos[k * 2] = p.dx;
        pos[k * 2 + 1] = p.dy;

        // Colors: eased weights.
        final c = Color.lerp(
          Color.lerp(s.colors[i00], s.colors[i10], su)!,
          Color.lerp(s.colors[i01], s.colors[i11], su)!,
          sv,
        )!;
        plain[k] = c.toARGB32();
        frost[k] = _frost(c).toARGB32();
        k++;
      }
    }

    return (
      plain: ui.Vertices.raw(
        ui.VertexMode.triangles,
        pos,
        colors: plain,
        indices: indices,
      ),
      frosted: ui.Vertices.raw(
        ui.VertexMode.triangles,
        pos,
        colors: frost,
        indices: indices,
      ),
    );
  }

  Color _frost(Color c) {
    final l = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    double f(double v) => (l + (v - l) * frostSaturation).clamp(0.0, 1.0);
    final saturated = Color.from(
      alpha: c.a,
      red: f(c.r),
      green: f(c.g),
      blue: f(c.b),
    );
    return Color.lerp(saturated, const Color(0xFFFFFFFF), 0.04)!;
  }
}

class _ParallaxNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}

// ---------------------------------------------------------------------------
// Scope + helpers for scrolling screens
// ---------------------------------------------------------------------------

class MeshBackdrop extends InheritedWidget {
  const MeshBackdrop({
    super.key,
    required this.controller,
    required super.child,
  });

  final MeshBackdropController controller;

  static MeshBackdropController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MeshBackdrop>()?.controller;

  @override
  bool updateShouldNotify(MeshBackdrop oldWidget) =>
      controller != oldWidget.controller;
}

extension MeshBackdropContext on BuildContext {
  /// The nearest background controller, or null when there is none.
  /// Does not subscribe the caller to changes.
  MeshBackdropController? get meshBackdrop =>
      getInheritedWidgetOfExactType<MeshBackdrop>()?.controller;
}

/// Wrap a subtree whose scrolling must NOT move the background (a small
/// inner list, a map, a picker).
class NoMeshParallax extends StatelessWidget {
  const NoMeshParallax({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: (_) => true, // swallow: never reaches MeshBackground
        child: child,
      );
}

// ---------------------------------------------------------------------------
// The background widget
// ---------------------------------------------------------------------------

int _stableHash(Object key) {
  // FNV-1a over the key's text: same key -> same layout, every launch.
  var h = 0x811c9dc5;
  for (final c in key.toString().codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  return h == 0 ? 1 : h;
}

/// Put this once above your pages. Glass widgets below it sample it
/// automatically; they fall back to a real BackdropFilter if it's absent.
///
/// The colors are static almost always. They animate only when:
///  * it first appears ([animateOnOpen]) - glow fades in,
///  * the layout changes ([seed] / [layout], or [pageKey] with
///    [newLayoutPerPage]),
///  * [intensity] / [palette] / the ColorScheme change.
/// Pages below it move the depth layers (scroll, [place]); see the file
/// header. Honors the platform "reduce motion" setting.
class MeshBackground extends StatefulWidget {
  const MeshBackground({
    super.key,
    required this.child,
    this.seed = 0,
    this.layout,
    this.intensity = 1.0,
    this.palette,
    this.accentMix = 0.0,
    this.animateOnOpen = true,
    this.duration = const Duration(milliseconds: 1100),
    this.openDuration = const Duration(milliseconds: 1600),
    this.parallax = true,
    this.parallaxStrength = 1.0,
    this.layerStyles = MeshLayerStyle.defaults,
    this.place = const MeshPlace(),
    this.pageKey,
    this.newLayoutPerPage = false,
    this.pageLayoutDuration = const Duration(milliseconds: 750),
    this.resetScrollKey,
  });

  final Widget child;

  /// Layout seed: 0 = [MeshLayout.classic], anything else = a random
  /// composition. Ignored when [layout] is given.
  final int seed;

  /// Explicit layout (e.g. [MeshLayout.classic] or a custom one).
  final MeshLayout? layout;

  final double intensity;
  final MeshPalette? palette;
  final double accentMix;
  final bool animateOnOpen;
  final Duration duration;
  final Duration openDuration;

  /// Listen to vertical ScrollNotifications from [child] and move the layers.
  final bool parallax;

  /// Overall strength of the effect (0 = still, 1 = default, 1.5 = bolder).
  final double parallaxStrength;

  /// Per-layer speed, lag and zoom (far, mid, near).
  final List<MeshLayerStyle> layerStyles;

  /// Where the current page sits (tab position and stack depth).
  final MeshPlace place;

  /// Identifies the current page (usually the route location). A change
  /// resets the scroll offset and, with [newLayoutPerPage], the layout.
  final Object? pageKey;

  /// Every [pageKey] gets its own random layout (stable: the same page always
  /// looks the same). Overrides [seed] / [layout].
  final bool newLayoutPerPage;

  /// How long the color morph between two pages' layouts takes.
  final Duration pageLayoutDuration;

  /// Overrides [pageKey] as the scroll-reset trigger.
  final Object? resetScrollKey;

  @override
  State<MeshBackground> createState() => _MeshBackgroundState();
}

class _MeshBackgroundState extends State<MeshBackground>
    with TickerProviderStateMixin {
  final GlobalKey _bgKey = GlobalKey(debugLabel: 'MeshBackground');
  MeshBackdropController? _c;
  ColorScheme? _scheme;
  MeshLayout? _layout;
  bool _reduceMotion = false;

  MeshLayout _layoutNow() {
    final key = widget.pageKey;
    if (widget.newLayoutPerPage && key != null) {
      return MeshLayout.forSeed(_stableHash('${widget.seed}|$key'));
    }
    return widget.layout ?? MeshLayout.forSeed(widget.seed);
  }

  MeshStack _target(ColorScheme cs) => MeshStack.fromLayout(
    cs,
    _layout!,
    palette: widget.palette,
    accentMix: widget.accentMix,
    intensity: widget.intensity,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cs = Theme.of(context).colorScheme;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _layout ??= _layoutNow();
    final target = _target(cs);
    final c = _c;
    if (c == null) {
      final open = widget.animateOnOpen && !_reduceMotion;
      final created = MeshBackdropController(
        vsync: this,
        initial: open ? MeshStack.hidden(target, cs.surface) : target,
        backgroundKey: _bgKey,
        duration: widget.duration,
        layerStyles: widget.layerStyles,
        parallaxEnabled: widget.parallax && !_reduceMotion,
        parallaxStrength: widget.parallaxStrength,
      )..setPlace(widget.place, animate: false);
      _c = created;
      if (open) created.animateTo(target, duration: widget.openDuration);
    } else {
      c.parallaxEnabled = widget.parallax && !_reduceMotion;
      if (cs != _scheme) _retarget(target, widget.duration);
    }
    _scheme = cs;
  }

  @override
  void didUpdateWidget(MeshBackground old) {
    super.didUpdateWidget(old);
    final c = _c;
    if (c != null) {
      c.parallaxStrength = widget.parallaxStrength;
      c.parallaxEnabled = widget.parallax && !_reduceMotion;
      if (old.place != widget.place) c.setPlace(widget.place);
      if ((old.resetScrollKey ?? old.pageKey) !=
          (widget.resetScrollKey ?? widget.pageKey)) {
        c.resetScroll();
      }
    }

    final nextLayout = _layoutNow();
    final layoutChanged = nextLayout != _layout;
    final colorsChanged =
        old.intensity != widget.intensity ||
        old.palette != widget.palette ||
        old.accentMix != widget.accentMix;
    if (layoutChanged || colorsChanged) {
      _layout = nextLayout;
      final cs = _scheme;
      if (cs != null) {
        final byPage = layoutChanged && widget.newLayoutPerPage;
        _retarget(
          _target(cs),
          byPage ? widget.pageLayoutDuration : widget.duration,
        );
      }
    }
  }

  void _retarget(MeshStack target, Duration duration) {
    final c = _c!;
    if (_reduceMotion) {
      c.jumpTo(target);
    } else {
      c.animateTo(target, duration: duration);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    // Only the vertical scroll view closest to the listener drives depth.
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _c?.setScroll(n.metrics.pixels);
    }
    return false; // keep bubbling for anyone else
  }

  @override
  Widget build(BuildContext context) {
    final c = _c!;
    final content = widget.parallax
        ? NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.child,
          )
        : widget.child;

    // BackdropGroup: any glass in `live` mode shares ONE backdrop capture.
    return BackdropGroup(
      child: MeshBackdrop(
        controller: c,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Safety net under the layers (they never travel far enough to
            // need it, but it keeps the page opaque during the open fade).
            ListenableBuilder(
              listenable: c,
              builder: (_, _) => ColoredBox(color: c.canvasColor),
            ),
            SizedBox.expand(
              key: _bgKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (var i = 0; i < MeshStack.layerCount; i++)
                    _ParallaxLayer(controller: c, index: i),
                ],
              ),
            ),
            content,
          ],
        ),
      ),
    );
  }
}

/// One depth layer: rasterised once into its own RepaintBoundary (wider than
/// the screen by [kMeshMargin] on each side, taller by [kMeshMarginY] below)
/// and moved with a compositor transform, so scrolling / tab changes never
/// repaint the mesh.
class _ParallaxLayer extends StatelessWidget {
  const _ParallaxLayer({required this.controller, required this.index});

  final MeshBackdropController controller;
  final int index;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final extended = size.width * (1 + 2 * kMeshMargin);
        final extendedH = size.height * (1 + kMeshMarginY);
        return AnimatedBuilder(
          animation: controller.parallax,
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minWidth: extended,
            maxWidth: extended,
            minHeight: extendedH,
            maxHeight: extendedH,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _LayerPainter(controller, index),
              ),
            ),
          ),
          builder: (_, child) => Transform(
            transform: controller.layerMatrix(index, size),
            child: child,
          ),
        );
      },
    );
  }
}

class _LayerPainter extends CustomPainter {
  _LayerPainter(this.controller, this.index) : super(repaint: controller);

  final MeshBackdropController controller;
  final int index;
  static final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height); // vertices live in unit space
    // BlendMode.dst: use the vertex colors only, ignore the paint.
    canvas.drawVertices(controller.layerVertices(index), BlendMode.dst, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LayerPainter old) =>
      old.controller != controller || old.index != index;
}
