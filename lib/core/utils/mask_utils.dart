// Unified mask utility functions for resizing, combining, inverting, and dilating masks
// Reduces duplication across the codebase

import 'package:flutter/material.dart';

/// Resizes a mask to target dimensions using nearest neighbor interpolation
List<List<bool>> resizeMask(
  List<List<bool>> mask,
  int origH,
  int origW,
  int targetH,
  int targetW,
) {
  final resized = List.generate(
    targetH,
    (_) => List<bool>.filled(targetW, false),
  );

  final scaleH = origH / targetH;
  final scaleW = origW / targetW;

  for (int y = 0; y < targetH; y++) {
    for (int x = 0; x < targetW; x++) {
      // Map target coordinates back to original mask coordinates
      final origY = (y * scaleH).round().clamp(0, origH - 1);
      final origX = (x * scaleW).round().clamp(0, origW - 1);
      resized[y][x] = mask[origY][origX];
    }
  }

  return resized;
}

/// Combines two masks using OR operation (union)
/// If either mask has a pixel set, the combined mask will have it set
List<List<bool>> combineMasks(List<List<bool>> mask1, List<List<bool>> mask2) {
  // Find max dimensions
  int maxHeight = 0;
  int maxWidth = 0;

  if (mask1.isNotEmpty) {
    maxHeight = mask1.length;
    if (mask1[0].isNotEmpty) {
      maxWidth = mask1[0].length;
    }
  }

  if (mask2.isNotEmpty) {
    maxHeight = maxHeight > mask2.length ? maxHeight : mask2.length;
    if (mask2[0].isNotEmpty) {
      maxWidth = maxWidth > mask2[0].length ? maxWidth : mask2[0].length;
    }
  }

  if (maxHeight == 0 || maxWidth == 0) {
    return mask1.isNotEmpty ? mask1 : mask2;
  }

  // Normalize masks to same size if needed
  List<List<bool>> normalizedMask1 = mask1;
  List<List<bool>> normalizedMask2 = mask2;

  if (mask1.length != maxHeight ||
      (mask1.isNotEmpty && mask1[0].length != maxWidth)) {
    normalizedMask1 = resizeMask(
      mask1,
      mask1.length,
      mask1.isNotEmpty ? mask1[0].length : 0,
      maxHeight,
      maxWidth,
    );
  }

  if (mask2.length != maxHeight ||
      (mask2.isNotEmpty && mask2[0].length != maxWidth)) {
    normalizedMask2 = resizeMask(
      mask2,
      mask2.length,
      mask2.isNotEmpty ? mask2[0].length : 0,
      maxHeight,
      maxWidth,
    );
  }

  // Combine masks using OR operation
  final combined = List.generate(
    maxHeight,
    (y) => List.generate(maxWidth, (x) {
      final m1 = (y < normalizedMask1.length && x < normalizedMask1[y].length)
          ? normalizedMask1[y][x]
          : false;
      final m2 = (y < normalizedMask2.length && x < normalizedMask2[y].length)
          ? normalizedMask2[y][x]
          : false;
      return m1 || m2; // OR operation - true if either is true
    }),
  );

  return combined;
}

/// Inverts a mask (true becomes false, false becomes true)
List<List<bool>> invertMask(List<List<bool>> mask) {
  return mask.map((row) => row.map((pixel) => !pixel).toList()).toList();
}

/// Dilates a mask by expanding it by the specified number of pixels
List<List<bool>> dilateMask(List<List<bool>> mask, int pixels) {
  if (mask.isEmpty || pixels <= 0) return mask;

  final height = mask.length;
  final width = mask.isNotEmpty ? mask[0].length : 0;
  if (width == 0) return mask;

  // Create a copy for the dilated result
  final dilated = List.generate(height, (_) => List<bool>.filled(width, false));

  // For each pixel in the original mask
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      if (mask[y][x]) {
        // Mark all pixels within the dilation radius
        for (int dy = -pixels; dy <= pixels; dy++) {
          for (int dx = -pixels; dx <= pixels; dx++) {
            final ny = y + dy;
            final nx = x + dx;

            // Check bounds and mark pixel
            if (ny >= 0 && ny < height && nx >= 0 && nx < width) {
              dilated[ny][nx] = true;
            }
          }
        }
      }
    }
  }

  return dilated;
}

/// Calculates the center (centroid) of a mask
/// Returns null if mask is empty
Offset? calculateMaskCenter(List<List<bool>> mask) {
  if (mask.isEmpty || mask[0].isEmpty) return null;

  int totalX = 0;
  int totalY = 0;
  int count = 0;

  for (int y = 0; y < mask.length; y++) {
    for (int x = 0; x < mask[y].length; x++) {
      if (mask[y][x]) {
        totalX += x;
        totalY += y;
        count++;
      }
    }
  }

  if (count > 0) {
    return Offset(totalX / count, totalY / count);
  } else {
    return null;
  }
}
