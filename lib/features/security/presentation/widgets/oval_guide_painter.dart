import 'package:material_ui/material_ui.dart';

/// Dims everything outside an oval cut-out and strokes the oval.
class OvalGuidePainter extends CustomPainter {
  OvalGuidePainter({
    required this.dim,
    required this.ring,
    required this.centerY,
  });

  final Color dim;
  final Color ring;
  final double centerY;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * .72;
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * centerY),
      width: w,
      height: w * 1.32,
    );
    final screen = Path()..addRect(Offset.zero & size);
    final hole = Path()..addOval(oval);
    canvas.drawPath(
      Path.combine(PathOperation.difference, screen, hole),
      Paint()..color = dim,
    );
    canvas.drawOval(
      oval,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = ring,
    );
  }

  @override
  bool shouldRepaint(OvalGuidePainter o) =>
      o.dim != dim || o.ring != ring || o.centerY != centerY;
}
