import 'package:flutter/material.dart';
import 'dart:ui' as ui;

/// Widget for showing visual indicators on the image
/// Shows target position (green) and light position (yellow/red)
class SpotlightIndicators extends StatelessWidget {
  final double? targetX; // 0.0-1.0 normalized
  final double? targetY;
  final double? lightX;
  final double? lightY;
  final Size imageSize;

  const SpotlightIndicators({
    super.key,
    this.targetX,
    this.targetY,
    this.lightX,
    this.lightY,
    required this.imageSize,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: imageSize,
      painter: _SpotlightIndicatorPainter(
        targetX: targetX,
        targetY: targetY,
        lightX: lightX,
        lightY: lightY,
      ),
    );
  }
}

class _SpotlightIndicatorPainter extends CustomPainter {
  final double? targetX;
  final double? targetY;
  final double? lightX;
  final double? lightY;

  _SpotlightIndicatorPainter({
    this.targetX,
    this.targetY,
    this.lightX,
    this.lightY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw target position marker (green circle)
    if (targetX != null && targetY != null) {
      final targetPaint = Paint()
        ..color = Colors.green
        ..style = PaintingStyle.fill;
      
      final targetOutlinePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      final targetPos = Offset(
        targetX! * size.width,
        targetY! * size.height,
      );

      // Draw circle
      canvas.drawCircle(targetPos, 12, targetPaint);
      canvas.drawCircle(targetPos, 12, targetOutlinePaint);

      // Draw label
      final textPainter = TextPainter(
        text: TextSpan(
          text: 'Target',
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.8),
                blurRadius: 2,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        targetPos + const Offset(15, -6),
      );
    }

    // Draw light position marker (yellow/red circle)
    if (lightX != null && lightY != null) {
      final lightPaint = Paint()
        ..color = Colors.orange
        ..style = PaintingStyle.fill;
      
      final lightOutlinePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      final lightPos = Offset(
        lightX! * size.width,
        lightY! * size.height,
      );

      // Draw circle
      canvas.drawCircle(lightPos, 12, lightPaint);
      canvas.drawCircle(lightPos, 12, lightOutlinePaint);

      // Draw label
      final textPainter = TextPainter(
        text: TextSpan(
          text: 'Light',
          style: TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.8),
                blurRadius: 2,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        lightPos + const Offset(15, -6),
      );

      // Draw direction line if both positions are set
      if (targetX != null && targetY != null) {
        final linePaint = Paint()
          ..color = Colors.orange.withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;

        canvas.drawLine(lightPos, Offset(targetX! * size.width, targetY! * size.height), linePaint);
      }
    }
  }

  @override
  bool shouldRepaint(_SpotlightIndicatorPainter oldDelegate) {
    return targetX != oldDelegate.targetX ||
        targetY != oldDelegate.targetY ||
        lightX != oldDelegate.lightX ||
        lightY != oldDelegate.lightY;
  }
}




