// Horizontal semicircle angle slider widget for zone rotation
// Allows users to set rotation angle (0-180 degrees) by dragging along a horizontal semicircle

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class CircularAngleSlider extends StatefulWidget {
  final double value; // Angle in degrees (0-180)
  final ValueChanged<double>? onChanged;
  final double size; // Width of the semicircle slider

  const CircularAngleSlider({
    super.key,
    required this.value,
    this.onChanged,
    this.size = 120.0,
  });

  @override
  State<CircularAngleSlider> createState() => _CircularAngleSliderState();
}

class _CircularAngleSliderState extends State<CircularAngleSlider> {
  bool _isDragging = false;

  // Convert horizontal position to angle (0-180 degrees)
  // Left edge = 0°, Right edge = 180°
  double _angleFromPosition(Offset center, Offset position, double radius) {
    final dx = position.dx - center.dx;
    
    // Clamp dx to semicircle bounds
    final clampedDx = dx.clamp(-radius, radius);
    
    // Calculate angle from horizontal position
    // For horizontal semicircle: left = 0°, center = 90°, right = 180°
    // We use acos to get angle from horizontal
    final normalizedX = clampedDx / radius; // -1 to 1
    final angleRad = math.acos(-normalizedX); // 0 to π (0° to 180°)
    final angleDeg = angleRad * 180 / math.pi;
    
    return angleDeg.clamp(0.0, 180.0);
  }

  void _handlePanUpdate(DragUpdateDetails details, Offset center, double radius) {
    final angle = _angleFromPosition(center, details.localPosition, radius);
    widget.onChanged?.call(angle);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final radius = widget.size / 2;
    final center = Offset(radius, radius); // Center of the semicircle
    
    // Calculate thumb position on horizontal semicircle
    // Angle 0° = left, 90° = top center, 180° = right
    final angleRad = widget.value * math.pi / 180;
    final thumbX = center.dx + radius * math.cos(math.pi - angleRad); // Horizontal position
    final thumbY = center.dy - radius * math.sin(math.pi - angleRad); // Vertical position (top semicircle)

    return GestureDetector(
      onPanStart: (details) {
        setState(() {
          _isDragging = true;
        });
        final angle = _angleFromPosition(center, details.localPosition, radius);
        widget.onChanged?.call(angle);
      },
      onPanUpdate: (details) {
        _handlePanUpdate(details, center, radius);
      },
      onPanEnd: (details) {
        setState(() {
          _isDragging = false;
        });
      },
      onTapDown: (details) {
        setState(() {
          _isDragging = true;
        });
        final angle = _angleFromPosition(center, details.localPosition, radius);
        widget.onChanged?.call(angle);
      },
      onTapUp: (details) {
        setState(() {
          _isDragging = false;
        });
      },
      child: Container(
        width: widget.size,
        height: widget.size / 2 + 20, // Height for semicircle + space for thumb
        child: CustomPaint(
          painter: _HorizontalSemicircleSliderPainter(
            angle: widget.value,
            thumbPosition: Offset(thumbX, thumbY),
            colors: colors,
            isDragging: _isDragging,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                '${widget.value.round()}°',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HorizontalSemicircleSliderPainter extends CustomPainter {
  final double angle;
  final Offset thumbPosition;
  final AppColors colors;
  final bool isDragging;

  _HorizontalSemicircleSliderPainter({
    required this.angle,
    required this.thumbPosition,
    required this.colors,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    // Draw horizontal semicircle (top half of circle)
    // Left edge = 0°, Right edge = 180°
    final semicircleRect = Rect.fromCircle(center: center, radius: radius);
    
    // Draw inactive track (full semicircle)
    final inactiveTrackPaint = Paint()
      ..color = colors.muted.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    
    // Draw top semicircle (from left to right, 0° to 180°)
    canvas.drawArc(
      semicircleRect,
      math.pi, // Start at left (180° in Flutter = 0° for us)
      math.pi, // Sweep 180° (full semicircle)
      false,
      inactiveTrackPaint,
    );

    // Draw active track (arc from 0° to current angle)
    final activeTrackPaint = Paint()
      ..color = colors.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    
    // Draw active arc from left (0°) to current angle
    // Convert angle: 0° = left (π in Flutter), 180° = right (0 in Flutter)
    final startAngle = math.pi; // Start at left (0°)
    final sweepAngle = (180 - angle) * math.pi / 180; // Sweep from left to current angle
    canvas.drawArc(
      semicircleRect,
      startAngle,
      sweepAngle,
      false,
      activeTrackPaint,
    );

    // Draw tick marks at 0°, 90°, and 180°
    final tickPaint = Paint()
      ..color = colors.muted.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    
    // Left tick (0°)
    final leftTickStart = Offset(center.dx - radius, center.dy);
    final leftTickEnd = Offset(center.dx - radius - 4, center.dy);
    canvas.drawLine(leftTickStart, leftTickEnd, tickPaint);
    
    // Center tick (90°)
    final centerTickStart = Offset(center.dx, center.dy - radius);
    final centerTickEnd = Offset(center.dx, center.dy - radius - 4);
    canvas.drawLine(centerTickStart, centerTickEnd, tickPaint);
    
    // Right tick (180°)
    final rightTickStart = Offset(center.dx + radius, center.dy);
    final rightTickEnd = Offset(center.dx + radius + 4, center.dy);
    canvas.drawLine(rightTickStart, rightTickEnd, tickPaint);

    // Draw thumb (circular indicator)
    final thumbPaint = Paint()
      ..color = colors.accent
      ..style = PaintingStyle.fill;
    canvas.drawCircle(thumbPosition, 12, thumbPaint);

    // Draw thumb outline for better visibility
    final thumbOutlinePaint = Paint()
      ..color = colors.background
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(thumbPosition, 12, thumbOutlinePaint);
    
    // Draw center dot for reference
    final centerDotPaint = Paint()
      ..color = colors.muted.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 4, centerDotPaint);
  }

  @override
  bool shouldRepaint(_HorizontalSemicircleSliderPainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.thumbPosition != thumbPosition ||
        oldDelegate.isDragging != isDragging;
  }
}

