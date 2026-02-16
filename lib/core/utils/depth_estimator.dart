import 'dart:async';
import 'dart:typed_data';
import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart';
import '../utils/onnxruntime_impl.dart' if (dart.library.html) '../utils/onnxruntime_stub.dart';

import './model_loader.dart';
import '../config/app_config.dart';
import '../cache/model_cache.dart';

// Use new cache system
final _depthCacheMap = <String, Float32List>{};

// Lock to prevent concurrent depth estimation
bool _isProcessingDepth = false;

/// ---------------------------------------------------------------------------
/// Resize depth map using bilinear interpolation
/// ---------------------------------------------------------------------------
Float32List _resizeDepth(
  Float32List depth,
  int inW,
  int inH,
  int outW,
  int outH,
) {
  final Float32List resized = Float32List(outW * outH);

  final double scaleX = inW / outW;
  final double scaleY = inH / outH;

  for (int y = 0; y < outH; y++) {
    for (int x = 0; x < outW; x++) {
      final double srcX = (x + 0.5) * scaleX - 0.5;
      final double srcY = (y + 0.5) * scaleY - 0.5;

      final int x0 = srcX.floor().clamp(0, inW - 1);
      final int y0 = srcY.floor().clamp(0, inH - 1);
      final int x1 = (x0 + 1).clamp(0, inW - 1);
      final int y1 = (y0 + 1).clamp(0, inH - 1);

      final double fx = srcX - x0;
      final double fy = srcY - y0;

      final double v00 = depth[y0 * inW + x0];
      final double v01 = depth[y0 * inW + x1];
      final double v10 = depth[y1 * inW + x0];
      final double v11 = depth[y1 * inW + x1];

      final double v0 = v00 * (1 - fx) + v01 * fx;
      final double v1 = v10 * (1 - fx) + v11 * fx;
      resized[y * outW + x] = v0 * (1 - fy) + v1 * fy;
    }
  }

  return resized;
}

/// ---------------------------------------------------------------------------
/// Normalize & resize depth map
/// ---------------------------------------------------------------------------
Float32List _normalizeAndResize(
  Float32List depth,
  int w,
  int h,
  int outW,
  int outH,
) {
  final minVal = depth.reduce((a, b) => a < b ? a : b);
  final maxVal = depth.reduce((a, b) => a > b ? a : b);

  final Float32List normalized = Float32List(depth.length);

  for (int i = 0; i < depth.length; i++) {
    normalized[i] = 1.0 - ((depth[i] - minVal) / (maxVal - minVal + 1e-6));
  }

  return _resizeDepth(normalized, w, h, outW, outH);
}

/// Helper function to describe nested structure for debugging
String _describeStructure(dynamic obj, {int depth = 0, int maxDepth = 5}) {
  if (depth > maxDepth) return '...';
  if (obj is List) {
    if (obj.isEmpty) return '[]';
    final firstType = obj[0].runtimeType;
    if (obj.length > 1) {
      return 'List<${firstType}>[${obj.length}]';
    }
    return 'List<${firstType}>[${obj.length}] -> ${_describeStructure(obj[0], depth: depth + 1)}';
  }
  return obj.runtimeType.toString();
}

/// ---------------------------------------------------------------------------
/// MAIN FUNCTION: Estimate Depth
/// ---------------------------------------------------------------------------
Future<Float32List> estimateDepth(String imagePath, {bool useCache = true}) async {
  // Wait if another depth estimation is in progress
  while (_isProcessingDepth) {
    await Future.delayed(const Duration(milliseconds: 50));
  }

  // Check cache first (before acquiring lock)
  if (useCache && AppConfig.depthCacheEnabled) {
    final cacheKey = depthMapCacheKey(imagePath);
    final cached = depthMapCache.get(cacheKey);
    if (cached != null) {
      // Convert List<List<double>> to Float32List
      final height = cached.length;
      final width = cached.isNotEmpty ? cached[0].length : 0;
      final flatList = Float32List(height * width);
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          flatList[y * width + x] = cached[y][x];
        }
      }
      print('DEBUG: Using cached depth map from new cache, length: ${flatList.length}');
      return flatList;
    }
    
    // Check old cache as fallback
    if (_depthCacheMap.containsKey(imagePath)) {
      final cached = _depthCacheMap[imagePath]!;
      print('DEBUG: Using cached depth map from old cache, length: ${cached.length}');
      return cached;
    }
  }

  // Acquire lock
  _isProcessingDepth = true;
  final totalTimer = Stopwatch()..start();

  try {
    print('[DepthEstimator] Starting depth estimation for: $imagePath');
    
    final session = await getDepthModel();

  /// Load image bytes
  Uint8List bytes;
  if (imagePath.startsWith('assets/')) {
    bytes = (await rootBundle.load(imagePath)).buffer.asUint8List();
  } else {
    bytes = await File(imagePath).readAsBytes();
  }

  final img.Image? image = img.decodeImage(bytes);
  if (image == null) throw Exception("Unable to decode image");

  final originalW = image.width;
  final originalH = image.height;

  /// Model expects 518×518 RGB
  final img.Image resized = img.copyResize(image, width: 518, height: 518);

  /// -----------------------------------------------------------------------
  /// Build input tensor 1×3×518×518 (Float32)
  /// -----------------------------------------------------------------------
  final Float32List inputTensor = Float32List(1 * 3 * 518 * 518);
  int idx = 0;

  for (int c = 0; c < 3; c++) {
    for (int y = 0; y < 518; y++) {
      for (int x = 0; x < 518; x++) {
        final p = resized.getPixel(x, y);
        switch (c) {
          case 0:
            inputTensor[idx++] = p.r / 255.0;
            break;
          case 1:
            inputTensor[idx++] = p.g / 255.0;
            break;
          case 2:
            inputTensor[idx++] = p.b / 255.0;
            break;
        }
      }
    }
  }

  final inputValue = OrtValueTensor.createTensorWithDataList(
    inputTensor,
    [1, 3, 518, 518],
  );

    /// -----------------------------------------------------------------------
    /// Run ONNX depth inference
    /// -----------------------------------------------------------------------
    final runOptions = OrtRunOptions();
    final inputs = <String, OrtValue>{"image": inputValue};
    final inferenceTimer = Stopwatch()..start();
    final outputs = await session.runAsync(runOptions, inputs);
    inferenceTimer.stop();
    print('[DepthEstimator] TIMER: inference took ${inferenceTimer.elapsedMilliseconds}.${(inferenceTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
    if (outputs == null || outputs.isEmpty) {
      throw Exception("Depth model returned no output.");
    }
    final outputValue = outputs[0];

    if (outputValue == null || outputValue.value == null) {
      throw Exception("Depth model returned null output.");
    }

    final output = outputValue.value;
    
    // Log output structure for debugging
    print('DEBUG: Output type: ${output.runtimeType}');
    if (output is List) {
      print('DEBUG: Output length: ${output.length}');
      if (output.isNotEmpty) {
        print('DEBUG: output[0] type: ${output[0].runtimeType}');
        if (output[0] is List && (output[0] as List).isNotEmpty) {
          print('DEBUG: output[0][0] type: ${(output[0] as List)[0].runtimeType}');
        }
      }
    }

    /// -----------------------------------------------------------------------
    /// Extract depth data (handles [1,1,H,W] or [1,H,W] or [H,W] shapes)
    /// -----------------------------------------------------------------------
    Float32List depthData;
    
    try {
      // Recursively extract the 2D depth map
      dynamic depth2D = output;
      
      // Unwrap batch dimension [1, ...] → [...]
      if (depth2D is List && depth2D.isNotEmpty) {
        depth2D = depth2D[0];
        print('DEBUG: After unwrapping batch, type: ${depth2D.runtimeType}');
        if (depth2D is List && depth2D.isNotEmpty) {
          print('DEBUG: First element type: ${depth2D[0].runtimeType}');
          print('DEBUG: First element is List: ${depth2D[0] is List}');
        }
      }
      
      // According to documentation: output shape is [1, H, W]
      // After batch unwrap (depth2D = output[0]): we should have [H, W] = List<List<double>>
      // But if output is [1, 1, H, W], after first unwrap we get [1, H, W], need to unwrap again
      
      // Keep unwrapping until we get a 2D structure [H, W]
      // A 2D structure has: depth2D[0] is List<double>, depth2D[0][0] is double
      while (depth2D is List && depth2D.isNotEmpty) {
        final firstElement = depth2D[0];
        if (firstElement is List && firstElement.isNotEmpty) {
          final secondElement = firstElement[0];
          // If secondElement is a List, we still have 3D structure, unwrap again
          // If secondElement is a number, we have 2D structure [H, W], stop
          if (secondElement is List) {
            depth2D = depth2D[0];
            print('DEBUG: Unwrapping dimension, new type: ${depth2D.runtimeType}');
          } else {
            // We have [H, W] (2D), stop unwrapping
            print('DEBUG: Reached 2D structure [H][W]');
            break;
          }
        } else {
          break;
        }
      }
      
      // Now depth2D should be [H][W] (List<List<double>>)
      if (depth2D is! List) {
        throw Exception("Expected List after unwrapping, got: ${depth2D.runtimeType}");
      }
      
      // Verify it's 2D (List<List<double>>)
      if (depth2D.isEmpty || depth2D[0] is! List) {
        throw Exception("Expected 2D List (List<List<double>>), but got: ${depth2D.runtimeType}");
      }
      
      final height = depth2D.length;
      final width = (depth2D[0] as List).length;
      print('DEBUG: Depth map dimensions: ${height}x${width} (expected 518x518)');
      
      // Flatten the 2D array
      final List<double> flat = [];
      for (final row in depth2D) {
        if (row is List) {
          for (final val in row) {
            if (val is double || val is int) {
              flat.add(val.toDouble());
            } else {
              print('ERROR: Unexpected value type in row: ${val.runtimeType}');
              throw Exception("Unexpected value type in depth output: ${val.runtimeType}");
            }
          }
        } else {
          print('ERROR: Row is not a List: ${row.runtimeType}');
          throw Exception("Expected List<List<double>>, but row is: ${row.runtimeType}");
        }
      }
      
      print('DEBUG: Flattened depth data length: ${flat.length} (expected ${518 * 518})');
      if (flat.length != 518 * 518) {
        throw Exception("Flattened depth data length mismatch: got ${flat.length}, expected ${518 * 518}");
      }
      depthData = Float32List.fromList(flat);
      
      print('DEBUG: depthData verified as Float32List, length: ${depthData.length}');
      
    } catch (e, stackTrace) {
      print('ERROR: Failed to extract depth data: $e');
      print('ERROR: Stack trace: $stackTrace');
      print('ERROR: Output structure: ${_describeStructure(output)}');
      rethrow;
    }

    /// Normalize + resize back to original image size
    print('DEBUG: Calling _normalizeAndResize with depthData length: ${depthData.length}');
    final Float32List normalized =
        _normalizeAndResize(depthData, 518, 518, originalW, originalH);
    
    print('DEBUG: Final normalized depth map length: ${normalized.length} (expected ${originalW * originalH})');

    /// Cache result in both old and new cache systems
    if (useCache && AppConfig.depthCacheEnabled) {
      // Convert Float32List to List<List<double>> for new cache
      final height = originalH;
      final width = originalW;
      final depthMap2D = List.generate(
        height,
        (y) => List<double>.generate(width, (x) => normalized[y * width + x]),
      );
      
      final cacheKey = depthMapCacheKey(imagePath);
      depthMapCache.put(cacheKey, depthMap2D);
      
      // Also keep in old cache for backward compatibility
      _depthCacheMap[imagePath] = normalized;
    }

    totalTimer.stop();
    print('[DepthEstimator] TIMER: estimateDepth total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
    print('[DepthEstimator] Depth estimation completed successfully');
    return normalized;
  } catch (e, stackTrace) {
    totalTimer.stop();
    print('[DepthEstimator] TIMER: estimateDepth total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (error)');
    print('ERROR in estimateDepth: $e');
    print('ERROR Stack trace: $stackTrace');
    print('ERROR Image path: $imagePath');
    rethrow;
  } finally {
    // Always release lock
    _isProcessingDepth = false;
    print('[DepthEstimator] Released depth processing lock');
  }
}

/// Clear depth cache (both old and new)
void clearDepthCache() {
  _depthCacheMap.clear();
  depthMapCache.clear();
}
