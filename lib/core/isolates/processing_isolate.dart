// Top-level isolate entry point for heavy image processing operations
// Handles pixel-by-pixel operations, color space conversions, and mask processing

import 'dart:isolate';
import 'dart:typed_data';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'isolate_communication.dart';

/// Top-level function for processing isolate
void processingIsolateEntry(Map<String, dynamic> message) async {
  final type = message['type'] as String;
  final replyPort = message['replyPort'] as SendPort;
  final progressPort = message['progressPort'] as SendPort?;

  try {
    switch (type) {
      case 'depth_mask_apply':
        await _handleDepthMaskApply(message, replyPort, progressPort);
        break;
      case 'color_space_convert':
        await _handleColorSpaceConvert(message, replyPort, progressPort);
        break;
      case 'mask_resize':
        await _handleMaskResize(message, replyPort, progressPort);
        break;
      case 'pixel_operations':
        await _handlePixelOperations(message, replyPort, progressPort);
        break;
      default:
        IsolateSerializer.sendError(replyPort, 'Unknown processing type: $type');
    }
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle depth mask application
Future<void> _handleDepthMaskApply(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  try {
    IsolateSerializer.sendProgress(progressPort, 'loading', 0.0,
        message: 'Loading image data...');

    final imageBytes = message['imageBytes'] as Uint8List;
    final depthMap = Float32List.fromList(
      (message['depthMap'] as List).cast<double>(),
    );
    final params = message['params'] as Map<String, dynamic>;

    // Decode image
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }

    final width = image.width;
    final height = image.height;

    IsolateSerializer.sendProgress(progressPort, 'processing', 0.3,
        message: 'Applying effects...');

    img.Image processed;
    final mode = params['mode'] as String;
    final feature = params['feature'] as String;

    if (mode == 'lighting') {
      if (feature == 'Spot Lighting') {
        processed = _applySpotlight(
          image,
          depthMap,
          width,
          height,
          params['spotlightXPosition'] as double,
          params['spotlightYPosition'] as double,
          params['spotlightDepthPosition'] as double,
          params['spotlightSpread'] as double,
          params['spotlightDepthTolerance'] as double,
          params['spotlightEdgeBlur'] as double,
          params['spotlightIntensity'] as double,
          params['spotlightBackgroundIntensity'] as double,
          params['spotlightFalloff'] as double,
        );
      } else if (feature == 'Tunnel Lighting') {
        processed = _applyTunnelLighting(
          image,
          depthMap,
          width,
          height,
          params['tunnelTargetDepth'] as double,
          params['tunnelIntensity'] as double,
          params['tunnelBeamWidth'] as double,
          params['tunnelBeamSoftness'] as double,
          params['tunnelAmbient'] as double,
        );
      } else {
        // Default: return original
        processed = img.copyResize(image, width: width, height: height);
      }
    } else {
      // Focus mode
      processed = _applyFocusMask(
        image,
        depthMap,
        width,
        height,
        feature,
        params['sliderValue'] as double,
      );
    }

    IsolateSerializer.sendProgress(progressPort, 'encoding', 0.9,
        message: 'Encoding result...');

    // Encode result
    final resultBytes = Uint8List.fromList(img.encodePng(processed));

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Complete');

    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'imageBytes': resultBytes,
      'width': width,
      'height': height,
    });
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle color space conversion
Future<void> _handleColorSpaceConvert(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  // Placeholder for color space conversion operations
  IsolateSerializer.sendError(replyPort, 'Color space conversion not yet implemented');
}

/// Handle mask resizing
Future<void> _handleMaskResize(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  // Placeholder for mask resizing operations
  IsolateSerializer.sendError(replyPort, 'Mask resizing not yet implemented');
}

/// Handle pixel operations
Future<void> _handlePixelOperations(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  // Placeholder for general pixel operations
  IsolateSerializer.sendError(replyPort, 'Pixel operations not yet implemented');
}

// ============================================================================
// Processing Functions (moved from depth_mask_applier.dart)
// ============================================================================

img.Image _applyTunnelLighting(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  double targetDepth,
  double intensity,
  double beamWidth,
  double beamSoftness,
  double ambient,
) {
  final processed = img.copyResize(image, width: width, height: height);
  final sigma = beamWidth / (beamSoftness * 0.5 + 1e-6);
  final twoSigmaSq = 2.0 * sigma * sigma;

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final depthValue = depth[idx].clamp(0.0, 1.0);
      final depthDistance = (depthValue - targetDepth).abs();
      final beamMask = math.exp(-(depthDistance * depthDistance) / twoSigmaSq);
      final lighting = (beamMask * intensity + ambient).clamp(0.0, 3.0);

      final px = processed.getPixel(x, y);
      final r = ((px.r.toInt() * lighting).clamp(0.0, 255.0)).round();
      final g = ((px.g.toInt() * lighting).clamp(0.0, 255.0)).round();
      final b = ((px.b.toInt() * lighting).clamp(0.0, 255.0)).round();

      processed.setPixel(x, y, img.ColorRgb8(r, g, b));
    }
  }

  return processed;
}

img.Image _applySpotlight(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  double xPosition,
  double yPosition,
  double depthPosition,
  double spread,
  double depthTolerance,
  double edgeBlur,
  double intensity,
  double backgroundIntensity,
  double falloff,
) {
  final processed = img.copyResize(image, width: width, height: height);
  final cx = xPosition;
  final cy = yPosition;
  final cd = depthPosition;
  final sigmaXY = spread * 0.8;
  final sigmaDepth = depthTolerance * 0.5;

  final spotlightMask = Float32List(width * height);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final xNorm = x / width;
      final yNorm = y / height;
      final dx = xNorm - cx;
      final dy = yNorm - cy;
      final xyDist = math.sqrt(dx * dx + dy * dy);
      final depthValue = depth[idx].clamp(0.0, 1.0);
      final depthDiff = (depthValue - cd).abs();

      final xyMask = math.exp(
        -(xyDist * xyDist) / (2 * sigmaXY * sigmaXY * falloff),
      );
      final depthMask = math.exp(
        -(depthDiff * depthDiff) / (2 * sigmaDepth * sigmaDepth),
      );

      spotlightMask[idx] = (xyMask * depthMask).clamp(0.0, 1.0);
    }
  }

  final blurAmount = (edgeBlur * 20).round().clamp(1, 20);
  final blurredMask = _applyBoxBlur(spotlightMask, width, height, blurAmount);

  final spotMult = intensity;
  final bgMult = backgroundIntensity;
  final backgroundMask = Float32List(width * height);
  for (int i = 0; i < backgroundMask.length; i++) {
    backgroundMask[i] = 1.0 - blurredMask[i];
  }

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final lighting = blurredMask[idx] * spotMult + backgroundMask[idx] * bgMult;
      final lightingClamped = lighting.clamp(0.0, 5.0);

      final px = processed.getPixel(x, y);
      final r = ((px.r.toInt() * lightingClamped).clamp(0.0, 255.0)).round();
      final g = ((px.g.toInt() * lightingClamped).clamp(0.0, 255.0)).round();
      final b = ((px.b.toInt() * lightingClamped).clamp(0.0, 255.0)).round();

      processed.setPixel(x, y, img.ColorRgb8(r, g, b));
    }
  }

  return processed;
}

img.Image _applyFocusMask(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  String feature,
  double sliderValue,
) {
  final processed = img.copyResize(image, width: width, height: height);
  final intensity = sliderValue.clamp(0, 1);

  switch (feature) {
    case "Depth":
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final idx = y * width + x;
          final d = depth[idx].clamp(0.0, 1.0);
          final px = processed.getPixel(x, y);

          final nr = (px.r.toInt() * (1 - intensity * 0.3) + (d * 255) * intensity * 0.3)
              .round();
          final ng = (px.g.toInt() * (1 - intensity * 0.3) + (d * 255) * intensity * 0.3)
              .round();
          final nb = (px.b.toInt() * (1 - intensity * 0.3) + 255 * intensity * 0.3).round();

          processed.setPixel(x, y, img.ColorRgb8(nr, ng, nb));
        }
      }
      break;

    case "Bokeh":
      final depthThreshold = 0.5;
      for (int y = 1; y < height - 1; y++) {
        for (int x = 1; x < width - 1; x++) {
          final idx = y * width + x;
          if (depth[idx] < depthThreshold) {
            int rs = 0, gs = 0, bs = 0, cnt = 0;

            for (int dy = -1; dy <= 1; dy++) {
              for (int dx = -1; dx <= 1; dx++) {
                final p = processed.getPixel(x + dx, y + dy);
                rs += p.r.toInt();
                gs += p.g.toInt();
                bs += p.b.toInt();
                cnt++;
              }
            }

            final ar = (rs / cnt).round();
            final ag = (gs / cnt).round();
            final ab = (bs / cnt).round();

            final px = processed.getPixel(x, y);
            final w = intensity;

            final nr = ((px.r.toInt() * (1 - w)) + (ar * w)).round();
            final ng = ((px.g.toInt() * (1 - w)) + (ag * w)).round();
            final nb = ((px.b.toInt() * (1 - w)) + (ab * w)).round();

            processed.setPixel(x, y, img.ColorRgb8(nr, ng, nb));
          }
        }
      }
      break;
  }

  return processed;
}

Float32List _applyBoxBlur(Float32List mask, int width, int height, int blurRadius) {
  if (blurRadius <= 0) return mask;

  final maxRadius = math.min(20, math.min(width, height) ~/ 20);
  final radius = blurRadius.clamp(1, maxRadius);

  if (radius <= 0 || width * height > 1000000) {
    if (width * height > 2000000) {
      return mask;
    }
  }

  final blurred = Float32List(mask.length);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      double sum = 0.0;
      int count = 0;

      final yStart = (y - radius).clamp(0, height - 1);
      final yEnd = (y + radius).clamp(0, height - 1);
      final xStart = (x - radius).clamp(0, width - 1);
      final xEnd = (x + radius).clamp(0, width - 1);

      for (int ny = yStart; ny <= yEnd; ny++) {
        for (int nx = xStart; nx <= xEnd; nx++) {
          final idx = ny * width + nx;
          sum += mask[idx];
          count++;
        }
      }

      final idx = y * width + x;
      blurred[idx] = count > 0 ? sum / count : mask[idx];
    }
  }

  return blurred;
}

