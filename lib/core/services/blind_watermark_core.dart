// Core blind watermarking algorithm using DCT
// Based on block-based DCT watermarking

import 'dart:math' as math;
import 'package:image/image.dart' as img;
import '../utils/dct_utils.dart';

class BlindWatermarkCore {
  final int passwordImg;
  final String mode;
  final int? processes;

  img.Image? _img;
  List<bool>? _wmBit;
  int _blockSize = 4; // Default block size
  
  // Performance optimization: max dimension for watermarking
  static const int _maxWatermarkDimension = 1920;

  BlindWatermarkCore({
    required this.passwordImg,
    this.mode = 'common',
    this.processes,
  });

  void readImgArr({required img.Image img}) {
    _img = img;
  }

  void readWm(List<bool> wmBit) {
    _wmBit = wmBit;
  }

  /// Embeds watermark into the image (optimized for high-resolution images)
  img.Image embed() {
    if (_img == null) {
      throw Exception('Image not loaded');
    }
    if (_wmBit == null) {
      throw Exception('Watermark not loaded');
    }

    var image = _img!;
    final watermark = _wmBit!;
    
    // OPTIMIZATION: Resize large images for faster processing
    final originalWidth = image.width;
    final originalHeight = image.height;
    final needsResize = originalWidth > _maxWatermarkDimension || 
                       originalHeight > _maxWatermarkDimension;
    
    if (needsResize) {
      final scale = _maxWatermarkDimension / 
                   (originalWidth > originalHeight ? originalWidth : originalHeight);
      final newWidth = (originalWidth * scale).round();
      final newHeight = (originalHeight * scale).round();
      image = img.copyResize(
        image,
        width: newWidth,
        height: newHeight,
        interpolation: img.Interpolation.linear,
      );
    }

    final height = image.height;
    final width = image.width;
    final isColor = image.numChannels > 1;

    // Calculate number of blocks
    final blocksY = height ~/ _blockSize;
    final blocksX = width ~/ _blockSize;
    final totalBlocks = blocksX * blocksY;

    if (watermark.length > totalBlocks) {
      throw Exception(
        'Watermark too large: ${watermark.length} bits, '
        'max: $totalBlocks blocks',
      );
    }

    // Create output image - use RGB for color images
    final output = isColor 
        ? img.Image(width: width, height: height, numChannels: 3)
        : img.Image(width: width, height: height);

    // Initialize random generator with password
    final random = math.Random(passwordImg);
    
    // OPTIMIZATION: Pre-allocate and reuse block array
    final block = List.generate(
      _blockSize,
      (i) => List<double>.filled(_blockSize, 0.0),
    );

    // Process each block
    int wmIndex = 0;
    for (int by = 0; by < blocksY; by++) {
      for (int bx = 0; bx < blocksX; bx++) {
        // Clear block for reuse
        for (int y = 0; y < _blockSize; y++) {
          for (int x = 0; x < _blockSize; x++) {
            block[y][x] = 0.0;
          }
        }

        for (int y = 0; y < _blockSize; y++) {
          for (int x = 0; x < _blockSize; x++) {
            final px = bx * _blockSize + x;
            final py = by * _blockSize + y;
            if (px < width && py < height) {
              final pixel = image.getPixel(px, py);
              // Extract luminance for color images, or use grayscale value
              final luminance = isColor
                  ? (pixel.r * 0.299 + pixel.g * 0.587 + pixel.b * 0.114)
                  : pixel.r.toDouble();
              block[y][x] = luminance - 128.0; // Center around 0
            }
          }
        }

        // Apply DCT
        final dctBlock = dct2D(block);

        // Embed watermark bit if available
        if (wmIndex < watermark.length) {
          final wmBit = watermark[wmIndex];
          // Use random position in DCT block (excluding DC component)
          final pos = random.nextInt(_blockSize * _blockSize - 1) + 1;
          final y = pos ~/ _blockSize;
          final x = pos % _blockSize;

          // Embed watermark by modifying DCT coefficient
          final alpha = 10.0; // Embedding strength
          if (wmBit) {
            dctBlock[y][x] = dctBlock[y][x].abs() + alpha;
          } else {
            dctBlock[y][x] = -(dctBlock[y][x].abs() + alpha);
          }
        }

        // Apply IDCT
        final reconstructedBlock = idct2D(dctBlock);

        // Write block back to output image
        for (int y = 0; y < _blockSize; y++) {
          for (int x = 0; x < _blockSize; x++) {
            final px = bx * _blockSize + x;
            final py = by * _blockSize + y;
            if (px < width && py < height) {
              final watermarkedLuminance = (reconstructedBlock[y][x] + 128.0)
                  .clamp(0.0, 255.0);
              
              if (isColor) {
                // For color images, preserve original color ratios
                final originalPixel = image.getPixel(px, py);
                final originalLuminance = (originalPixel.r * 0.299 +
                        originalPixel.g * 0.587 +
                        originalPixel.b * 0.114);
                
                // Calculate luminance difference
                final deltaY = watermarkedLuminance - originalLuminance;
                
                // Apply to each channel while preserving color
                final newR = (originalPixel.r + deltaY).clamp(0.0, 255.0).toInt();
                final newG = (originalPixel.g + deltaY).clamp(0.0, 255.0).toInt();
                final newB = (originalPixel.b + deltaY).clamp(0.0, 255.0).toInt();
                
                output.setPixel(px, py, img.ColorRgb8(newR, newG, newB));
              } else {
                // For grayscale images
                final value = watermarkedLuminance.toInt();
                output.setPixel(px, py, img.ColorRgb8(value, value, value));
              }
            }
          }
        }

        if (wmIndex < watermark.length) {
          wmIndex++;
        }
      }
    }

    // OPTIMIZATION: Resize back to original dimensions if needed
    if (needsResize) {
      return img.copyResize(
        output,
        width: originalWidth,
        height: originalHeight,
        interpolation: img.Interpolation.linear,
      );
    }

    // Output is already in the correct format (color or grayscale)
    return output;
  }

  /// Extracts watermark from the image
  List<double> extract({required img.Image image, required List<int> wmShape}) {
    final grayImage = image.numChannels == 1
        ? image
        : img.grayscale(image);

    final height = grayImage.height;
    final width = grayImage.width;
    final wmSize = wmShape[0] * wmShape[1];

    // Calculate number of blocks
    final blocksY = height ~/ _blockSize;
    final blocksX = width ~/ _blockSize;

    final extracted = List<double>.filled(wmSize, 0.0);

    // Initialize random generator with password
    final random = math.Random(passwordImg);

    // Process each block
    int wmIndex = 0;
    for (int by = 0; by < blocksY && wmIndex < wmSize; by++) {
      for (int bx = 0; bx < blocksX && wmIndex < wmSize; bx++) {
        // Extract block
        final block = List.generate(
          _blockSize,
          (i) => List<double>.filled(_blockSize, 0.0),
        );

        for (int y = 0; y < _blockSize; y++) {
          for (int x = 0; x < _blockSize; x++) {
            final px = bx * _blockSize + x;
            final py = by * _blockSize + y;
            if (px < width && py < height) {
              final pixel = grayImage.getPixel(px, py);
              block[y][x] = pixel.r.toDouble() - 128.0;
            }
          }
        }

        // Apply DCT
        final dctBlock = dct2D(block);

        // Extract watermark bit
        final pos = random.nextInt(_blockSize * _blockSize - 1) + 1;
        final yPos = pos ~/ _blockSize;
        final xPos = pos % _blockSize;

        // Extract by checking sign of DCT coefficient
        extracted[wmIndex] = dctBlock[yPos][xPos] >= 0 ? 1.0 : 0.0;

        wmIndex++;
      }
    }

    return extracted;
  }

  /// Extracts watermark using k-means clustering (more robust)
  List<double> extractWithKmeans({
    required img.Image image,
    required List<int> wmShape,
  }) {
    // For simplicity, use regular extract
    // K-means would require additional implementation
    return extract(image: image, wmShape: wmShape);
  }
}

