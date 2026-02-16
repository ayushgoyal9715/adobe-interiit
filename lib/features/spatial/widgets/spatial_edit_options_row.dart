// Assumptions:
// - Row of circular edit option buttons
// - Different options for Lighting and Focus modes
// - Horizontal scrollable if needed
// - Uses SpatialEditOptionButton widget

import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'spatial_edit_option_button.dart';
import 'spatial_mode_nav.dart';

class SpatialEditOptionsRow extends StatelessWidget {
  final SpatialMode mode;
  final String? selectedOption;
  final Function(String)? onOptionTap;

  const SpatialEditOptionsRow({
    super.key,
    required this.mode,
    this.selectedOption,
    this.onOptionTap,
  });

  @override
  Widget build(BuildContext context) {
    final options = _lightingOptions;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: options.asMap().entries.map((entry) {
            final index = entry.key;
            final option = entry.value;
            return Padding(
              padding: EdgeInsets.only(
                right: index < options.length - 1 ? 12.0 : 0.0,
              ),
              child: SpatialEditOptionButton(
                label: option['label'] as String,
                icon: option['icon'] as Widget?,
                iconData: option['iconData'] as IconData?,
                isSelected: selectedOption == option['label'],
                onTap: () => onOptionTap?.call(option['label'] as String),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  static final List<Map<String, dynamic>> _lightingOptions = [
    {
      'label': 'Tunnel Lighting',
      'icon': _buildTunnelIcon(),
    },
    {
      'label': 'Cone Spotlight',
      'icon': _buildSpotlightIcon(),
    },
    {
      'label': 'Area Spotlighting',
      'icon': _buildSpotlightIcon(),
    },
    {
      'label': 'Zone Lighting',
      'icon': _buildZoneLightingIcon(),
    },
  ];

  static final List<Map<String, dynamic>> _focusOptions = [
    {
      'label': 'Depth',
      'iconData': Icons.ac_unit, // Snowflake-like icon
    },
    {
      'label': 'Bokeh',
      'icon': _buildBokehIcon(),
    },
    {
      'label': 'Edit',
      'iconData': Icons.edit,
    },
  ];

  static Widget _buildBokehIcon() {
    return CustomPaint(
      size: const Size(24, 24),
      painter: BokehIconPainter(),
    );
  }

  static Widget _buildTunnelIcon() {
    return CustomPaint(
      size: const Size(24, 24),
      painter: TunnelIconPainter(),
    );
  }

  static Widget _buildSpotlightIcon() {
    return CustomPaint(
      size: const Size(24, 24),
      painter: SpotlightIconPainter(),
    );
  }

  static Widget _buildZoneLightingIcon() {
    return CustomPaint(
      size: const Size(24, 24),
      painter: ZoneLightingIconPainter(),
    );
  }
}

class DashedSquarePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    const padding = 4.0;
    const dashWidth = 3.0;
    const dashSpace = 2.0;
    final rect = Rect.fromLTWH(
      padding,
      padding,
      size.width - padding * 2,
      size.height - padding * 2,
    );

    // Draw dashed square by drawing each edge with dashes
    _drawDashedLine(
      canvas,
      paint,
      Offset(rect.left, rect.top),
      Offset(rect.right, rect.top),
      dashWidth,
      dashSpace,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(rect.right, rect.top),
      Offset(rect.right, rect.bottom),
      dashWidth,
      dashSpace,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(rect.right, rect.bottom),
      Offset(rect.left, rect.bottom),
      dashWidth,
      dashSpace,
    );
    _drawDashedLine(
      canvas,
      paint,
      Offset(rect.left, rect.bottom),
      Offset(rect.left, rect.top),
      dashWidth,
      dashSpace,
    );
  }

  void _drawDashedLine(
    Canvas canvas,
    Paint paint,
    Offset start,
    Offset end,
    double dashWidth,
    double dashSpace,
  ) {
    final path = Path();
    final distance = (end - start).distance;
    final direction = (end - start) / distance;
    double currentDistance = 0;

    while (currentDistance < distance) {
      final dashStart = start + direction * currentDistance;
      final dashEnd = start + direction * (currentDistance + dashWidth).clamp(0.0, distance);
      path.moveTo(dashStart.dx, dashStart.dy);
      path.lineTo(dashEnd.dx, dashEnd.dy);
      currentDistance += dashWidth + dashSpace;
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BokehIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Outer circle
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2 - 2,
      paint,
    );

    // Inner circle
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 4,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class TunnelIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Draw concentric circles to represent tunnel/beam effect
    // Outer circle
    canvas.drawCircle(center, radius, paint);
    
    // Middle circle
    canvas.drawCircle(center, radius * 0.6, paint);
    
    // Inner circle (beam center)
    canvas.drawCircle(center, radius * 0.3, paint);
    
    // Draw lines radiating from center to show beam effect
    for (int i = 0; i < 8; i++) {
      final angle = (i * 3.14159 * 2) / 8;
      final start = Offset(
        center.dx + (radius * 0.3) * math.cos(angle),
        center.dy + (radius * 0.3) * math.sin(angle),
      );
      final end = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawLine(start, end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SpotlightIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Draw spotlight beam (cone shape pointing down)
    final path = Path();
    // Top arc (light source)
    path.moveTo(center.dx - radius * 0.4, center.dy - radius * 0.6);
    path.quadraticBezierTo(
      center.dx,
      center.dy - radius * 0.8,
      center.dx + radius * 0.4,
      center.dy - radius * 0.6,
    );
    
    // Beam lines from top to bottom
    path.lineTo(center.dx + radius * 0.6, center.dy + radius * 0.3);
    path.moveTo(center.dx - radius * 0.4, center.dy - radius * 0.6);
    path.lineTo(center.dx - radius * 0.6, center.dy + radius * 0.3);
    
    // Bottom arc (light spread)
    path.moveTo(center.dx - radius * 0.6, center.dy + radius * 0.3);
    path.quadraticBezierTo(
      center.dx,
      center.dy + radius * 0.5,
      center.dx + radius * 0.6,
      center.dy + radius * 0.3,
    );
    
    // Center circle (light source)
    canvas.drawCircle(Offset(center.dx, center.dy - radius * 0.6), radius * 0.15, paint);
    
    // Draw the beam path
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ZoneLightingIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Draw three horizontal layers representing far/center/near zones
    // Top layer (far zone)
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - radius * 0.7,
        center.dy - radius * 0.5,
        radius * 1.4,
        radius * 0.2,
      ),
      paint,
    );
    
    // Middle layer (center zone) - slightly thicker
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - radius * 0.7,
        center.dy - radius * 0.1,
        radius * 1.4,
        radius * 0.25,
      ),
      paint,
    );
    
    // Bottom layer (near zone)
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx - radius * 0.7,
        center.dy + radius * 0.3,
        radius * 1.4,
        radius * 0.2,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

