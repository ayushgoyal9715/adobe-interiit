import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'thumb_circle.dart';

class ManualMappingPad extends StatelessWidget {
  const ManualMappingPad({
    super.key,
    required this.normalizedPosition,
    required this.onPositionChanged,
    required this.size,
    this.indicatorSize = 32,
  });

  final Offset normalizedPosition;
  final ValueChanged<Offset> onPositionChanged;
  final double size;
  final double indicatorSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Manual Mapping Pad',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: size,
            height: size,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final controlSize = constraints.biggest.shortestSide;
                final indicatorLeft =
                    (normalizedPosition.dx * controlSize) - (indicatorSize / 2);
                final indicatorTop =
                    (normalizedPosition.dy * controlSize) - (indicatorSize / 2);

                final clampedIndicatorLeft =
                    indicatorLeft.clamp(0.0, controlSize - indicatorSize);
                final clampedIndicatorTop =
                    indicatorTop.clamp(0.0, controlSize - indicatorSize);

                void handle(Offset localPosition) {
                  final dx = (localPosition.dx.clamp(0.0, controlSize)) / controlSize;
                  final dy = (localPosition.dy.clamp(0.0, controlSize)) / controlSize;
                  onPositionChanged(Offset(dx, dy));
                }

                return GestureDetector(
                  onPanDown: (details) => handle(details.localPosition),
                  onPanUpdate: (details) => handle(details.localPosition),
                  child: CustomPaint(
                    painter: _DotGridPainter(),
                    child: Stack(
                      children: [
                        Positioned(
                          left: clampedIndicatorLeft,
                          top: clampedIndicatorTop,
                          child: ThumbCircle(
                            size: indicatorSize,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.fill;

    const step = 16.0;
    for (double y = step / 2; y < size.height; y += step) {
      for (double x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

