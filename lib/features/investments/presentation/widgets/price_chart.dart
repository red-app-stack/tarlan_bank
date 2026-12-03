import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Line chart with a gradient under the line that fades from 50% alpha at the
/// top of the line to fully transparent at the bottom.
///
/// Interactive: drag to scrub; [onScrub] reports the point index (null on
/// release). Compact charts (sparklines) pass `interactive: false`.
class PriceChart extends StatefulWidget {
  const PriceChart({
    super.key,
    required this.values,
    required this.color,
    this.height = 160,
    this.strokeWidth = 2,
    this.interactive = true,
    this.liveDot = false,
    this.onScrub,
  });

  final List<double> values;
  final Color color;
  final double height;
  final double strokeWidth;
  final bool interactive;
  final bool liveDot;
  final ValueChanged<int?>? onScrub;

  @override
  State<PriceChart> createState() => _PriceChartState();
}

class _PriceChartState extends State<PriceChart> {
  int? _index;
  final Stopwatch _tick = Stopwatch()..start();

  void _scrub(double dx, double width) {
    final n = widget.values.length;
    if (n < 2 || width <= 0) return;
    final i = (dx / width * (n - 1)).round().clamp(0, n - 1);
    if (i == _index) return;
    // Haptics: one click per new point, at most every 40 ms.
    if (_tick.elapsedMilliseconds >= 40) {
      HapticFeedback.selectionClick();
      _tick.reset();
    }
    setState(() => _index = i);
    widget.onScrub?.call(i);
  }

  void _end() {
    if (_index == null) return;
    setState(() => _index = null);
    widget.onScrub?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final paint = RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: ChartPainter(
          values: widget.values,
          color: widget.color,
          strokeWidth: widget.strokeWidth,
          scrubIndex: _index,
          liveDot: widget.liveDot,
          crosshairColor: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
    if (!widget.interactive) {
      return SizedBox(height: widget.height, child: paint);
    }
    return LayoutBuilder(
      builder: (context, c) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => _scrub(d.localPosition.dx, c.maxWidth),
        onHorizontalDragUpdate: (d) => _scrub(d.localPosition.dx, c.maxWidth),
        onHorizontalDragEnd: (_) => _end(),
        onHorizontalDragCancel: _end,
        child: SizedBox(height: widget.height, child: paint),
      ),
    );
  }
}

class ChartPainter extends CustomPainter {
  const ChartPainter({
    required this.values,
    required this.color,
    required this.strokeWidth,
    this.scrubIndex,
    this.liveDot = false,
    this.crosshairColor = const Color(0xFFFFFFFF),
  });

  final List<double> values;
  final Color color;
  final double strokeWidth;
  final int? scrubIndex;
  final bool liveDot;
  final Color crosshairColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.isEmpty) return;
    var lo = values.reduce((a, b) => a < b ? a : b);
    var hi = values.reduce((a, b) => a > b ? a : b);
    if (hi == lo) {
      hi += 1;
      lo -= 1;
    }
    final pad = (hi - lo) * 0.05;
    lo -= pad;
    hi += pad;
    final inset = strokeWidth + 2;
    final h = size.height - inset * 2;
    Offset at(int i) => Offset(
      i / (values.length - 1) * size.width,
      inset + (1 - (values[i] - lo) / (hi - lo)) * h,
    );

    final line = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final p = at(i);
      line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    // Fill: 50% alpha at the highest point of the line, 0% at the bottom.
    final top = line.getBounds().top;
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTRB(0, top, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );

    final s = scrubIndex;
    if (s != null) {
      final p = at(s);
      canvas.drawLine(
        Offset(p.dx, 0),
        Offset(p.dx, size.height),
        Paint()
          ..strokeWidth = 1
          ..color = crosshairColor.withValues(alpha: 0.35),
      );
      canvas.drawCircle(p, 5, Paint()..color = color);
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = crosshairColor,
      );
    } else if (liveDot) {
      final p = at(values.length - 1);
      canvas.drawCircle(p, 6, Paint()..color = color.withValues(alpha: 0.25));
      canvas.drawCircle(p, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(ChartPainter old) =>
      old.values != values ||
      old.color != color ||
      old.scrubIndex != scrubIndex ||
      old.strokeWidth != strokeWidth ||
      old.liveDot != liveDot;
}

/// Axis-free mini chart for list rows and tiles (at most 32 points).
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.color,
    this.width = 64,
    this.height = 28,
  });

  final List<double> values;
  final Color color;
  final double width;
  final double height;

  static List<double> thin(List<double> v, int max) {
    if (v.length <= max) return v;
    return [
      for (var i = 0; i < max; i++)
        v[lerpDouble(0, v.length - 1, i / (max - 1))!.round()],
    ];
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: RepaintBoundary(
      child: CustomPaint(
        painter: ChartPainter(
          values: thin(values, 32),
          color: color,
          strokeWidth: 1.5,
        ),
      ),
    ),
  );
}
