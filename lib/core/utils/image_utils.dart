// Unified image utility functions for decoding, resizing, and temp file creation
// Reduces duplication across the codebase

import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'image_cache.dart';

/// Decodes an image file with unified error handling and caching
/// Returns null if decoding fails
/// Uses image cache for performance optimization
Future<img.Image?> decodeImageFile(File imageFile, {bool useCache = true}) async {
  try {
    if (!imageFile.existsSync()) {
      print('[ImageUtils] File does not exist: ${imageFile.path}');
      return null;
    }

    // Try to get from cache first
    if (useCache) {
      final cachedImage = ImageCache().get(imageFile);
      if (cachedImage != null) {
        return cachedImage;
      }
    }

    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);

    if (image == null) {
      print('[ImageUtils] Failed to decode image: ${imageFile.path}');
      return null;
    }

    // Store in cache
    if (useCache) {
      ImageCache().put(imageFile, image);
    }

    return image;
  } catch (e) {
    print('[ImageUtils] Error decoding image ${imageFile.path}: $e');
    return null;
  }
}

/// Resizes an image for display purposes (maintains aspect ratio)
/// If image is smaller than maxSize, returns original
img.Image resizeImageForDisplay(img.Image image, {int maxSize = 1920}) {
  if (image.width <= maxSize && image.height <= maxSize) {
    return image;
  }

  final scale =
      maxSize / (image.width > image.height ? image.width : image.height);
  final newWidth = (image.width * scale).round();
  final newHeight = (image.height * scale).round();

  return img.copyResize(
    image,
    width: newWidth,
    height: newHeight,
    interpolation: img.Interpolation.linear,
  );
}

/// Resizes an image for processing (maintains aspect ratio)
/// Similar to resizeImageForDisplay but with different default max size
img.Image resizeImageForProcessing(img.Image image, {int maxSize = 2048}) {
  if (image.width <= maxSize && image.height <= maxSize) {
    return image;
  }

  final scale =
      maxSize / (image.width > image.height ? image.width : image.height);
  final newWidth = (image.width * scale).round();
  final newHeight = (image.height * scale).round();

  return img.copyResize(
    image,
    width: newWidth,
    height: newHeight,
    interpolation: img.Interpolation.linear,
  );
}

/// Creates a temporary image file with a unique name
/// Returns the created File
Future<File> createTempImageFile(
  Uint8List imageBytes, {
  String prefix = 'image',
}) async {
  final tempDir = Directory.systemTemp;
  final timestamp = DateTime.now().millisecondsSinceEpoch;
  final tempFile = File('${tempDir.path}/${prefix}_$timestamp.png');
  await tempFile.writeAsBytes(imageBytes);
  return tempFile;
}

/// Creates a temporary image file from an img.Image
/// Returns the created File
Future<File> createTempImageFileFromImage(
  img.Image image, {
  String prefix = 'image',
}) async {
  final imageBytes = img.encodePng(image);
  return createTempImageFile(imageBytes, prefix: prefix);
}

/// Gets image dimensions from a file without fully decoding
/// Returns (width, height) or null if failed
Future<(int, int)?> getImageDimensions(File imageFile) async {
  try {
    final image = await decodeImageFile(imageFile);
    if (image == null) return null;
    return (image.width, image.height);
  } catch (e) {
    print('[ImageUtils] Error getting image dimensions: $e');
    return null;
  }
}

/// Top-level function for isolate-based image resizing
/// Resizes image to 1080p max (1920px maximum dimension) if it exceeds this size
/// Returns path to resized file, or null if no resize needed or error occurred
/// This function must be top-level to be used with compute()
Future<String?> resizeImageTo1080pIsolate(String imagePath) async {
  try {
    final imageFile = File(imagePath);
    if (!imageFile.existsSync()) {
      print('[ImageUtils] File does not exist: $imagePath');
      return null;
    }

    // Read and decode image
    final imageBytes = await imageFile.readAsBytes();
    final decodedImage = img.decodeImage(imageBytes);
    if (decodedImage == null) {
      print('[ImageUtils] Failed to decode image: $imagePath');
      return null;
    }

    const maxSize = 1920; // 1080p max dimension
    if (decodedImage.width <= maxSize && decodedImage.height <= maxSize) {
      return null; // No resize needed
    }

    final scale = maxSize /
        (decodedImage.width > decodedImage.height
            ? decodedImage.width
            : decodedImage.height);
    final newWidth = (decodedImage.width * scale).round();
    final newHeight = (decodedImage.height * scale).round();

    final resized = img.copyResize(
      decodedImage,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.linear,
    );

    // Save resized image to temp file
    final resizedBytes = img.encodePng(resized);
    final tempDir = Directory.systemTemp;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final resizedFile = File('${tempDir.path}/resized_1080p_$timestamp.png');
    await resizedFile.writeAsBytes(resizedBytes);

    print(
      '[ImageUtils] Resized image from ${decodedImage.width}x${decodedImage.height} to ${newWidth}x${newHeight}',
    );
    return resizedFile.path;
  } catch (e) {
    print('[ImageUtils] Error resizing image in isolate: $e');
    return null; // Return null to use original on error
  }
}
