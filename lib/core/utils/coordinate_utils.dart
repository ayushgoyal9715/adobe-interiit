// Unified coordinate conversion utilities for image tap handling
// Reduces duplication across the codebase

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'image_utils.dart';

/// Converts a tap position (local to widget) to image coordinates
/// Handles BoxFit.contain calculation
/// Returns null if conversion fails
Future<Offset?> getImageCoordinates(
  Offset localPosition,
  RenderBox? renderBox,
  File imageFile,
) async {
  if (renderBox == null) return null;

  final image = await decodeImageFile(imageFile);
  if (image == null) return null;

  final originalWidth = image.width.toDouble();
  final originalHeight = image.height.toDouble();

  // Calculate displayed image size and offsets (BoxFit.contain)
  final displaySize = renderBox.size;
  final imageAspectRatio = originalWidth / originalHeight;
  final displayAspectRatio = displaySize.width / displaySize.height;

  double displayedWidth, displayedHeight, offsetX, offsetY;

  if (imageAspectRatio > displayAspectRatio) {
    // Image is wider - fit to width
    displayedWidth = displaySize.width;
    displayedHeight = displaySize.width / imageAspectRatio;
    offsetX = 0;
    offsetY = (displaySize.height - displayedHeight) / 2;
  } else {
    // Image is taller - fit to height
    displayedHeight = displaySize.height;
    displayedWidth = displaySize.height * imageAspectRatio;
    offsetX = (displaySize.width - displayedWidth) / 2;
    offsetY = 0;
  }

  // Convert local position to image coordinates
  final imageX =
      ((localPosition.dx - offsetX) / displayedWidth) * originalWidth;
  final imageY =
      ((localPosition.dy - offsetY) / displayedHeight) * originalHeight;

  // Clamp to image bounds
  final clampedX = imageX.clamp(0.0, originalWidth);
  final clampedY = imageY.clamp(0.0, originalHeight);

  return Offset(clampedX, clampedY);
}

/// Converts a tap position using pre-decoded image dimensions
/// More efficient when image is already decoded
Offset? getImageCoordinatesFromDecoded(
  Offset localPosition,
  RenderBox? renderBox,
  double originalWidth,
  double originalHeight,
) {
  if (renderBox == null) return null;

  // Calculate displayed image size and offsets (BoxFit.contain)
  final displaySize = renderBox.size;
  final imageAspectRatio = originalWidth / originalHeight;
  final displayAspectRatio = displaySize.width / displaySize.height;

  double displayedWidth, displayedHeight, offsetX, offsetY;

  if (imageAspectRatio > displayAspectRatio) {
    // Image is wider - fit to width
    displayedWidth = displaySize.width;
    displayedHeight = displaySize.width / imageAspectRatio;
    offsetX = 0;
    offsetY = (displaySize.height - displayedHeight) / 2;
  } else {
    // Image is taller - fit to height
    displayedHeight = displaySize.height;
    displayedWidth = displaySize.height * imageAspectRatio;
    offsetX = (displaySize.width - displayedWidth) / 2;
    offsetY = 0;
  }

  // Convert local position to image coordinates
  final imageX =
      ((localPosition.dx - offsetX) / displayedWidth) * originalWidth;
  final imageY =
      ((localPosition.dy - offsetY) / displayedHeight) * originalHeight;

  // Clamp to image bounds
  final clampedX = imageX.clamp(0.0, originalWidth);
  final clampedY = imageY.clamp(0.0, originalHeight);

  return Offset(clampedX, clampedY);
}
