import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/image_display.dart';
import 'thumb_circle.dart';

class MappingCanvas extends StatelessWidget {
  const MappingCanvas({
    super.key,
    required this.imageFile,
    required this.imageSize,
    required this.normalizedPosition,
    required this.markerSize,
  });

  final File imageFile;
  final Size imageSize;
  final Offset normalizedPosition;
  final double markerSize;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableSize = Size(constraints.maxWidth, constraints.maxHeight);
        final displayedSize = _containSize(availableSize, imageSize);
        final horizontalPadding = (availableSize.width - displayedSize.width) / 2;
        final verticalPadding = (availableSize.height - displayedSize.height) / 2;

        final markerLeft = horizontalPadding + (normalizedPosition.dx * displayedSize.width) -
            (markerSize / 2);
        final markerTop = verticalPadding + (normalizedPosition.dy * displayedSize.height) -
            (markerSize / 2);
        final clampedLeft = markerLeft.clamp(
          horizontalPadding,
          horizontalPadding + displayedSize.width - markerSize,
        );
        final clampedTop = markerTop.clamp(
          verticalPadding,
          verticalPadding + displayedSize.height - markerSize,
        );

        return Stack(
          children: [
            Align(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  width: displayedSize.width,
                  height: displayedSize.height,
                  child: ImageDisplay(
                    imageFile: imageFile,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Positioned(
              left: clampedLeft,
              top: clampedTop,
              child: ThumbCircle(
                size: markerSize,
                color: Theme.of(context).colorScheme.inversePrimary,
              ),
            ),
          ],
        );
      },
    );
  }

  Size _containSize(Size container, Size content) {
    if (content.width == 0 || content.height == 0) {
      return Size.zero;
    }
    final widthScale = container.width / content.width;
    final heightScale = container.height / content.height;
    final scale = math.min(widthScale, heightScale);
    return Size(content.width * scale, content.height * scale);
  }
}

