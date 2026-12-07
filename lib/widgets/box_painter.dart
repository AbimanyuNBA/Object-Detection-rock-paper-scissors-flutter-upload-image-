import 'package:flutter/material.dart';
import '../services/detector_service.dart';

class DetectionBoxPainter extends CustomPainter {
  final List<Detection> detections;
  final Size imageSize;

  DetectionBoxPainter({
    required this.detections,
    required this.imageSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width == 0 || imageSize.height == 0) return;

    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    final Paint boxPaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final Paint labelBgPaint = Paint()
      ..color = Colors.green
      ..style = PaintingStyle.fill;

    for (final detection in detections) {
      final double left = detection.x1 * scaleX;
      final double top = detection.y1 * scaleY;
      final double right = detection.x2 * scaleX;
      final double bottom = detection.y2 * scaleY;

      final Rect rect = Rect.fromLTRB(left, top, right, bottom);
      canvas.drawRect(rect, boxPaint);

      final String labelText =
          '${detection.label} ${(detection.score * 100).toStringAsFixed(0)}%';

      final TextSpan textSpan = TextSpan(
        text: labelText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      );

      final TextPainter textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      final double labelTop =
          (top - textPainter.height - 6).clamp(0.0, size.height);
      final Rect bgRect = Rect.fromLTWH(
        left,
        labelTop,
        textPainter.width + 10,
        textPainter.height + 4,
      );

      canvas.drawRect(bgRect, labelBgPaint);
      textPainter.paint(canvas, Offset(left + 5, labelTop + 2));
    }
  }

  @override
  bool shouldRepaint(covariant DetectionBoxPainter oldDelegate) {
    return oldDelegate.detections != detections ||
        oldDelegate.imageSize != imageSize;
  }
}