// Unified base64 encoding and compression utilities
// Reduces duplication across the codebase

import 'dart:convert';
import 'package:image/image.dart' as img;

/// Compresses an image to base64 with size constraints
/// Returns base64 string that fits within maxSizeKB
String compressImageToBase64(img.Image image, {int maxSizeKB = 900}) {
  int quality = 85;
  String base64String;
  int base64SizeKB;
  img.Image processedImage = image;

  do {
    final jpegBytes = img.encodeJpg(processedImage, quality: quality);
    base64String = base64Encode(jpegBytes);
    base64SizeKB = base64String.length ~/ 1024;

    if (base64SizeKB > maxSizeKB) {
      if (quality > 50) {
        quality -= 10;
      } else {
        final currentWidth = processedImage.width;
        final currentHeight = processedImage.height;
        final newWidth = (currentWidth * 0.8).round();
        final newHeight = (currentHeight * 0.8).round();
        processedImage = img.copyResize(
          processedImage,
          width: newWidth,
          height: newHeight,
          interpolation: img.Interpolation.linear,
        );
        quality = 85;
      }
    }
  } while (base64SizeKB > maxSizeKB &&
      (quality > 30 || processedImage.width > 512));

  return base64String;
}

/// Converts a mask to base64 encoded PNG
/// Returns base64 string, resizing if needed to fit within maxSizeKB
String maskToBase64(
  List<List<bool>> mask,
  int imageWidth,
  int imageHeight, {
  int maxSizeKB = 900,
}) {
  final maskImage = img.Image(width: imageWidth, height: imageHeight);

  for (int y = 0; y < imageHeight; y++) {
    for (int x = 0; x < imageWidth; x++) {
      if (y < mask.length && x < mask[y].length && mask[y][x]) {
        maskImage.setPixel(x, y, img.ColorRgb8(255, 255, 255));
      } else {
        maskImage.setPixel(x, y, img.ColorRgb8(0, 0, 0));
      }
    }
  }

  // Convert to true grayscale before encoding
  final grayscaleMask = img.grayscale(maskImage);
  var maskBytes = img.encodePng(grayscaleMask);
  var base64String = base64Encode(maskBytes);
  var base64SizeKB = base64String.length ~/ 1024;

  if (base64SizeKB > maxSizeKB) {
    final newWidth = (imageWidth * 0.8).round();
    final newHeight = (imageHeight * 0.8).round();
    final resizedMask = img.copyResize(
      grayscaleMask,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.linear,
    );
    maskBytes = img.encodePng(resizedMask);
    base64String = base64Encode(maskBytes);
  }

  return base64String;
}
