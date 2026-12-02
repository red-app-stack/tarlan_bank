import 'package:material_ui/material_ui.dart';

/// 50% black over the camera, with a clear hole for the scan window.
class ScannerOverlay extends CustomPainter {
  const ScannerOverlay({required this.scanWindow, this.borderRadius = 28});

  final Rect scanWindow;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(scanWindow, Radius.circular(borderRadius)),
      );
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.5));
  }

  @override
  bool shouldRepaint(ScannerOverlay oldDelegate) =>
      scanWindow != oldDelegate.scanWindow ||
      borderRadius != oldDelegate.borderRadius;
}
