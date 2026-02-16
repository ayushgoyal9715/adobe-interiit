// Diagonal light streaks overlay for background
// Creates elegant blurred diagonal light streaks as an overlay layer

import 'package:flutter/material.dart';
import 'dart:math' as math;

class LightStreaksOverlay extends StatelessWidget {
  const LightStreaksOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _LightStreaksPainter(),
        size: Size.infinite,
      ),
    );
  }
}

class _LightStreaksPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Create multiple diagonal light streaks with varying opacities and positions
    
    // Main diagonal streak from top-left to bottom-right
    _drawDiagonalStreak(
      canvas,
      size,
      start: Offset(size.width * 0.1, 0),
      end: Offset(size.width * 0.9, size.height * 0.8),
      width: size.width * 0.4,
      color: Colors.white.withValues(alpha: 0.06),
      blurRadius: 120,
    );

    // Secondary diagonal streak from mid-left to bottom-right
    _drawDiagonalStreak(
      canvas,
      size,
      start: Offset(0, size.height * 0.3),
      end: Offset(size.width * 0.7, size.height),
      width: size.width * 0.35,
      color: const Color(0xFF9D4EDD).withValues(alpha: 0.08),
      blurRadius: 100,
    );

    // Tertiary diagonal streak from top-right to mid-bottom
    _drawDiagonalStreak(
      canvas,
      size,
      start: Offset(size.width * 0.8, 0),
      end: Offset(size.width * 0.3, size.height * 0.7),
      width: size.width * 0.3,
      color: Colors.white.withValues(alpha: 0.04),
      blurRadius: 90,
    );

    // Accent streak with magenta tint
    _drawDiagonalStreak(
      canvas,
      size,
      start: Offset(size.width * 0.5, 0),
      end: Offset(size.width, size.height * 0.6),
      width: size.width * 0.25,
      color: const Color(0xFF7B2CBF).withValues(alpha: 0.05),
      blurRadius: 80,
    );

    // Draw defined linear streak objects with clear edges
    _drawLinearStreakObjects(canvas, size);
  }

  void _drawLinearStreakObjects(Canvas canvas, Size size) {
    // Linear streak object 1 - Top diagonal
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.15, size.height * 0.05),
      end: Offset(size.width * 0.85, size.height * 0.35),
      width: 2.5,
      color: Colors.white.withValues(alpha: 0.12),
    );

    // Linear streak object 2 - Middle diagonal
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.05, size.height * 0.4),
      end: Offset(size.width * 0.75, size.height * 0.75),
      width: 2.0,
      color: const Color(0xFF9D4EDD).withValues(alpha: 0.15),
    );

    // Linear streak object 3 - Bottom diagonal
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.3, size.height * 0.6),
      end: Offset(size.width * 0.95, size.height * 0.9),
      width: 2.0,
      color: Colors.white.withValues(alpha: 0.10),
    );

    // Linear streak object 4 - Right side diagonal
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.7, size.height * 0.1),
      end: Offset(size.width * 0.9, size.height * 0.5),
      width: 1.5,
      color: const Color(0xFF7B2CBF).withValues(alpha: 0.12),
    );

    // Linear streak object 5 - Left side diagonal
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.1, size.height * 0.5),
      end: Offset(size.width * 0.4, size.height * 0.85),
      width: 1.5,
      color: Colors.white.withValues(alpha: 0.08),
    );

    // Linear streak object 6 - Top-right to center
    _drawLinearStreak(
      canvas,
      size,
      start: Offset(size.width * 0.8, size.height * 0.15),
      end: Offset(size.width * 0.5, size.height * 0.55),
      width: 2.0,
      color: const Color(0xFF9D4EDD).withValues(alpha: 0.10),
    );
  }

  void _drawDiagonalStreak(
    Canvas canvas,
    Size size, {
    required Offset start,
    required Offset end,
    required double width,
    required Color color,
    required double blurRadius,
  }) {
    // Calculate the angle and perpendicular direction for the streak width
    final direction = end - start;
    final angle = (direction.direction + 1.5708); // Perpendicular angle (90 degrees in radians)

    // Calculate perpendicular offsets for width
    final perpX = math.cos(angle) * width * 0.5;
    final perpY = math.sin(angle) * width * 0.5;

    // Create a path for the diagonal streak (trapezoid shape)
    final path = Path()
      ..moveTo(start.dx - perpX, start.dy - perpY)
      ..lineTo(start.dx + perpX, start.dy + perpY)
      ..lineTo(end.dx + perpX, end.dy + perpY)
      ..lineTo(end.dx - perpX, end.dy - perpY)
      ..close();

    // Draw the streak with a solid color and blur for soft edges
    final paint = Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius)
      ..blendMode = BlendMode.plus;

    canvas.drawPath(path, paint);

    // Add a subtle center highlight line for extra brightness
    final centerPaint = Paint()
      ..color = color.withValues(alpha: color.opacity * 0.2)
      ..strokeWidth = 3
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius * 0.4)
      ..blendMode = BlendMode.plus
      ..style = PaintingStyle.stroke;

    final centerPath = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);

    canvas.drawPath(centerPath, centerPaint);
  }

  void _drawLinearStreak(
    Canvas canvas,
    Size size, {
    required Offset start,
    required Offset end,
    required double width,
    required Color color,
  }) {
    // Draw a defined linear streak with clear edges
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);

    // Main streak line
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..blendMode = BlendMode.plus;

    canvas.drawPath(path, paint);

    // Add a subtle glow around the streak for depth
    final glowPaint = Paint()
      ..color = color.withValues(alpha: color.opacity * 0.3)
      ..strokeWidth = width * 2.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
      ..blendMode = BlendMode.plus;

    canvas.drawPath(path, glowPaint);
  }

  @override
  bool shouldRepaint(_LightStreaksPainter oldDelegate) => false;
}

