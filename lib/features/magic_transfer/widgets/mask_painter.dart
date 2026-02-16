// Custom painter for mask overlay visualization

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class MaskPainter extends CustomPainter {
  final ui.Image maskImage;
  final File imageFile;
  int? _imageWidth;
  int? _imageHeight;

  MaskPainter(this.maskImage, this.imageFile) {
    _loadImageDimensions();
  }

  void _loadImageDimensions() {
    try {
      final imageBytes = imageFile.readAsBytesSync();
      final decodedImage = img.decodeImage(imageBytes);
      if (decodedImage != null) {
        _imageWidth = decodedImage.width;
        _imageHeight = decodedImage.height;
      }
    } catch (e) {
      print('[MaskPainter] Error loading image dimensions: $e');
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (maskImage.width == 0 || maskImage.height == 0) {
      print('[MaskPainter] Mask image has zero dimensions');
      return;
    }
    if (_imageWidth == null || _imageHeight == null) {
      _loadImageDimensions();
      if (_imageWidth == null || _imageHeight == null) {
        print('[MaskPainter] Failed to load image dimensions');
        return;
      }
    }

    // Calculate image display size and position (matching BoxFit.contain)
    final imageAspectRatio = _imageWidth! / _imageHeight!;
    final displayAspectRatio = size.width / size.height;

    double displayedWidth, displayedHeight, offsetX, offsetY;

    if (imageAspectRatio > displayAspectRatio) {
      displayedWidth = size.width;
      displayedHeight = size.width / imageAspectRatio;
      offsetX = 0;
      offsetY = (size.height - displayedHeight) / 2;
    } else {
      displayedHeight = size.height;
      displayedWidth = size.height * imageAspectRatio;
      offsetX = (size.width - displayedWidth) / 2;
      offsetY = 0;
    }

    final rect = Rect.fromLTWH(
      offsetX,
      offsetY,
      displayedWidth,
      displayedHeight,
    );

    // Use blend mode to ensure red overlay is visible
    // Note: drawImageRect uses GPU-accelerated scaling, so even if maskImage
    // is smaller than the display size, scaling will be handled efficiently by the GPU
    final paint = Paint()
      ..blendMode = BlendMode.srcOver
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;

    canvas.drawImageRect(
      maskImage,
      Rect.fromLTWH(
        0,
        0,
        maskImage.width.toDouble(),
        maskImage.height.toDouble(),
      ),
      rect,
      paint,
    );
  }

  @override
  bool shouldRepaint(MaskPainter oldDelegate) {
    return oldDelegate.maskImage != maskImage ||
        oldDelegate.imageFile != imageFile;
  }
}

