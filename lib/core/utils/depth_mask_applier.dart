import 'dart:typed_data';
import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'depth_estimator.dart';
import 'image_utils.dart';
import 'surface_normals.dart';
import 'vector3d.dart';
import '../../features/spatial/widgets/spatial_mode_nav.dart';

/// ------------------------------------------------------------
/// * FINAL CLEAN VERSION *
/// Depth map is ALWAYS Float32List from estimateDepth()
/// No nested-list flattening is needed here.
/// ------------------------------------------------------------

Future<File?> applyDepthMaskToImage({
  required File imageFile,
  required String feature,
  required SpatialMode mode,
  double sliderValue = 0.5,
  // Tunnel lighting parameters
  double? tunnelTargetDepth,
  double? tunnelIntensity,
  double? tunnelBeamWidth,
  double? tunnelBeamSoftness,
  double? tunnelAmbient,
  // Cone Spotlight parameters (3D cone-based)
  double? spotlightTargetX,
  double? spotlightTargetY,
  double? spotlightTargetZ,
  double? spotlightLightX,
  double? spotlightLightY,
  double? spotlightLightZ,
  double? spotlightConeAngle,
  // Area Spotlighting parameters (2D Gaussian-based)
  double? spotlightXPosition,
  double? spotlightYPosition,
  double? spotlightDepthPosition,
  double? spotlightSpread,
  double? spotlightDepthTolerance,
  double? spotlightEdgeBlur,
  // Shared spotlight parameters
  double? spotlightIntensity,
  double? spotlightBackgroundIntensity,
  double? spotlightFalloff,
  // Zone lighting parameters
  double? zoneCenter,
  double? zoneBandwidth,
  double? zoneAngle,
  double? zoneTapX,
  double? zoneTapY,
  double? centerBrightness,
  double? centerContrast,
  double? centerTint,
  double? centerWarmth,
  double? farBrightness,
  double? farContrast,
  double? farTint,
  double? farWarmth,
  double? nearBrightness,
  double? nearContrast,
  double? nearTint,
  double? nearWarmth,
  // Visualization flag
  bool visualizeZone = false,
}) async {
  try {
    print("=== applyDepthMaskToImage START ===");
    print("Image: ${imageFile.path}");

    if (!imageFile.existsSync()) {
      print("ERROR: File not found!");
      return null;
    }

    // -----------------------------
    // 1. CALL DEPTH ESTIMATOR
    // -----------------------------
    print("DEBUG: Calling estimateDepth...");
    final Float32List depthMap = await estimateDepth(
      imageFile.path,
      useCache: true,
    );
    print("DEBUG: Depth returned, length = ${depthMap.length}");

    // -----------------------------
    // 2. DECODE IMAGE
    // -----------------------------
    final originalImage = await decodeImageFile(imageFile);
    if (originalImage == null) {
      print("ERROR: Could not decode image");
      return null;
    }

    final originalWidth = originalImage.width;
    final originalHeight = originalImage.height;
    final originalExpected = originalWidth * originalHeight;

    print("DEBUG: Original image size = ${originalWidth}x${originalHeight}");
    print("DEBUG: Original depth map length = ${depthMap.length}");

    if (depthMap.length != originalExpected) {
      print("❗ WARNING: depthMap size mismatch");
    }

    // -----------------------------
    // 2.5. IMAGE IS ALREADY RESIZED TO 1080p MAX IN ImageState
    // -----------------------------
    // Images are already resized to 1080p max (1920px) when selected,
    // so no additional resizing is needed here
    final image = originalImage;
    final workingDepthMap = depthMap;
    final width = originalWidth;
    final height = originalHeight;

    print("DEBUG: Working image size = ${width}x${height}");
    print("DEBUG: Working depth map length = ${workingDepthMap.length}");

    // -----------------------------
    // 3. APPLY MASK OR VISUALIZE ZONES
    // -----------------------------
    img.Image processed;
    if (mode == SpatialMode.lighting) {
      // Check for Cone Spotlight (3D cone-based)
      if (feature == 'Cone Spotlight' &&
          spotlightTargetX != null &&
          spotlightTargetY != null &&
          spotlightTargetZ != null &&
          spotlightLightX != null &&
          spotlightLightY != null &&
          spotlightLightZ != null &&
          spotlightConeAngle != null &&
          spotlightIntensity != null &&
          spotlightBackgroundIntensity != null &&
          spotlightFalloff != null) {
        processed = _applyConeSpotlight(
          image,
          workingDepthMap,
          width,
          height,
          spotlightTargetX,
          spotlightTargetY,
          spotlightTargetZ,
          spotlightLightX,
          spotlightLightY,
          spotlightLightZ,
          spotlightConeAngle,
          spotlightIntensity,
          spotlightBackgroundIntensity,
          spotlightFalloff,
        );
      } else if (feature == 'Area Spotlighting' &&
          spotlightXPosition != null &&
          spotlightYPosition != null &&
          spotlightDepthPosition != null &&
          spotlightSpread != null &&
          spotlightDepthTolerance != null &&
          spotlightEdgeBlur != null &&
          spotlightIntensity != null &&
          spotlightBackgroundIntensity != null &&
          spotlightFalloff != null) {
        // Area Spotlighting (2D Gaussian-based) - use legacy implementation
        processed = _applySpotlight(
          image,
          workingDepthMap,
          width,
          height,
          spotlightXPosition,
          spotlightYPosition,
          spotlightDepthPosition,
          spotlightSpread,
          spotlightDepthTolerance,
          spotlightEdgeBlur,
          spotlightIntensity,
          spotlightBackgroundIntensity,
          spotlightFalloff,
        );
      } else if (feature == 'Tunnel Lighting' &&
          tunnelTargetDepth != null &&
          tunnelIntensity != null &&
          tunnelBeamWidth != null &&
          tunnelBeamSoftness != null &&
          tunnelAmbient != null) {
        processed = _applyTunnelLighting(
          image,
          workingDepthMap,
          width,
          height,
          tunnelTargetDepth,
          tunnelIntensity,
          tunnelBeamWidth,
          tunnelBeamSoftness,
          tunnelAmbient,
        );
      } else if (feature == 'Zone Lighting') {
        if (visualizeZone && zoneCenter != null && zoneBandwidth != null) {
          // Show visualization overlay
          processed = _visualizeZoneConfiguration(
            image,
            workingDepthMap,
            width,
            height,
            zoneCenter,
            zoneBandwidth,
            zoneAngle,
            zoneTapX,
            zoneTapY,
          );
        } else if (zoneCenter != null &&
            zoneBandwidth != null &&
            centerBrightness != null &&
            centerContrast != null &&
            centerTint != null &&
            centerWarmth != null &&
            farBrightness != null &&
            farContrast != null &&
            farTint != null &&
            farWarmth != null &&
            nearBrightness != null &&
            nearContrast != null &&
            nearTint != null &&
            nearWarmth != null) {
          // Apply actual zone lighting
          processed = _applyZoneLighting(
            image,
            workingDepthMap,
            width,
            height,
            zoneCenter,
            zoneBandwidth,
            zoneAngle,
            zoneTapX,
            zoneTapY,
            centerBrightness,
            centerContrast,
            centerTint,
            centerWarmth,
            farBrightness,
            farContrast,
            farTint,
            farWarmth,
            nearBrightness,
            nearContrast,
            nearTint,
            nearWarmth,
          );
        } else {
          processed = img.copyResize(image, width: width, height: height);
        }
      } else {
        // No other lighting features supported
        processed = img.copyResize(image, width: width, height: height);
      }
    } else {
      processed = _applyFocusMask(
        image,
        workingDepthMap,
        width,
        height,
        feature,
        sliderValue,
      );
    }

    // -----------------------------
    // 4. RESULT IS ALREADY AT CORRECT SIZE
    // -----------------------------
    // Image is already at the correct size (1080p max), no resizing needed
    final finalProcessed = processed;

    // -----------------------------
    // 5. SAVE OUTPUT
    // -----------------------------
    // Use timestamp to create unique file path so Image.file widget reloads
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = imageFile.path.replaceAll(
      RegExp(r'\.[^.]+$'),
      "_processed_$timestamp.png",
    );

    final File outFile = File(outputPath);
    await outFile.writeAsBytes(img.encodePng(finalProcessed));

    print("DEBUG: Saved processed file → $outputPath");
    print("=== applyDepthMaskToImage END ===");
    return outFile;
  } catch (e, st) {
    print("ERROR in applyDepthMaskToImage: $e");
    print(st);
    return null;
  }
}

/// ------------------------------------------------------------
/// RESIZE DEPTH MAP (Bilinear Interpolation)
/// ------------------------------------------------------------
Float32List _resizeDepthMap(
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

/// ------------------------------------------------------------
/// TUNNEL LIGHTING
/// ------------------------------------------------------------
img.Image _applyTunnelLighting(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  double targetDepth, // 0.0-1.0
  double intensity, // 0.0-2.0
  double beamWidth, // 0.05-0.5
  double beamSoftness, // 1.0-20.0
  double ambient, // 0.0-1.0
) {
  print("DEBUG: _applyTunnelLighting");

  final processed = img.copyResize(image, width: width, height: height);

  // Calculate sigma for Gaussian falloff
  final sigma = beamWidth / (beamSoftness * 0.5 + 1e-6);
  final twoSigmaSq = 2.0 * sigma * sigma;

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final depthValue = depth[idx].clamp(0.0, 1.0);

      // Calculate depth distance from target
      final depthDistance = (depthValue - targetDepth).abs();

      // Gaussian beam mask
      final beamMask = math.exp(-(depthDistance * depthDistance) / twoSigmaSq);

      // Combine intensity and ambient
      final lighting = (beamMask * intensity + ambient).clamp(0.0, 3.0);

      // Apply to pixel
      final px = processed.getPixel(x, y);
      final r = ((px.r.toInt() * lighting).clamp(0.0, 255.0)).round();
      final g = ((px.g.toInt() * lighting).clamp(0.0, 255.0)).round();
      final b = ((px.b.toInt() * lighting).clamp(0.0, 255.0)).round();

      processed.setPixel(x, y, img.ColorRgb8(r, g, b));
    }
  }

  return processed;
}

/// ------------------------------------------------------------
/// SPOTLIGHT
/// ------------------------------------------------------------
img.Image _applySpotlight(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  double xPosition, // 0.0-1.0 (normalized)
  double yPosition, // 0.0-1.0 (normalized)
  double depthPosition, // 0.0-1.0 (normalized)
  double spread, // 0.1-1.0 (normalized, maps to 10-100%)
  double depthTolerance, // 0.05-0.6 (normalized, maps to 5-60%)
  double edgeBlur, // 0.1-1.5 (normalized, maps to 10-150 pixels)
  double intensity, // 0.5-5.0 (normalized, maps to 50-500%)
  double backgroundIntensity, // 0.0-1.0 (normalized, maps to 0-100%)
  double falloff, // 0.3-3.0
) {
  print("DEBUG: _applySpotlight");

  final processed = img.copyResize(image, width: width, height: height);

  // Normalize parameters (convert from normalized ranges to actual values)
  final cx = xPosition; // Already 0-1
  final cy = yPosition; // Already 0-1
  final cd = depthPosition; // Already 0-1
  final spreadNorm = spread; // Already 0.1-1.0
  final depthToleranceNorm = depthTolerance; // Already 0.05-0.6

  // Calculate sigma values for Gaussian falloff
  final sigmaXY = spreadNorm * 0.8;
  final sigmaDepth = depthToleranceNorm * 0.5;

  // Create XY and depth masks
  final spotlightMask = Float32List(width * height);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;

      // Normalized coordinates (0.0 to 1.0)
      final xNorm = x / width;
      final yNorm = y / height;

      // Calculate XY distance from center
      final dx = xNorm - cx;
      final dy = yNorm - cy;
      final xyDist = math.sqrt(dx * dx + dy * dy);

      // Calculate depth difference
      final depthValue = depth[idx].clamp(0.0, 1.0);
      final depthDiff = (depthValue - cd).abs();

      // Create XY mask (Gaussian falloff)
      final xyMask = math.exp(
        -(xyDist * xyDist) / (2 * sigmaXY * sigmaXY * falloff),
      );

      // Create depth mask (Gaussian falloff)
      final depthMask = math.exp(
        -(depthDiff * depthDiff) / (2 * sigmaDepth * sigmaDepth),
      );

      // Combine masks (volumetric masking)
      spotlightMask[idx] = (xyMask * depthMask).clamp(0.0, 1.0);
    }
  }

  // Apply simple box blur for edge softness (simplified version)
  // Note: Full Gaussian blur would be ideal but box blur is simpler and faster
  // Limit blur radius to prevent performance issues on large images
  final blurAmount = (edgeBlur * 20).round().clamp(
    1,
    20,
  ); // Reduced from 150 to 20 for performance
  final blurredMask = _applyBoxBlur(spotlightMask, width, height, blurAmount);

  // Calculate intensity multipliers
  final spotMult = intensity; // Already in 0.5-5.0 range
  final bgMult = backgroundIntensity; // Already in 0.0-1.0 range

  // Create background mask
  final backgroundMask = Float32List(width * height);
  for (int i = 0; i < backgroundMask.length; i++) {
    backgroundMask[i] = 1.0 - blurredMask[i];
  }

  // Apply lighting
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;

      // Create lighting map
      final lighting =
          blurredMask[idx] * spotMult + backgroundMask[idx] * bgMult;
      final lightingClamped = lighting.clamp(0.0, 5.0);

      // Apply to pixel
      final px = processed.getPixel(x, y);
      final r = ((px.r.toInt() * lightingClamped).clamp(0.0, 255.0)).round();
      final g = ((px.g.toInt() * lightingClamped).clamp(0.0, 255.0)).round();
      final b = ((px.b.toInt() * lightingClamped).clamp(0.0, 255.0)).round();

      processed.setPixel(x, y, img.ColorRgb8(r, g, b));
    }
  }

  return processed;
}

/// ------------------------------------------------------------
/// CONE SPOTLIGHT (3D cone-based)
/// ------------------------------------------------------------
img.Image _applyConeSpotlight(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  double targetX, // 0.0-1.0 (normalized)
  double targetY, // 0.0-1.0 (normalized)
  double targetZ, // 0.0-1.0 (normalized depth)
  double lightX, // -100 to 200 (raw value)
  double lightY, // -100 to 200 (raw value)
  double lightZ, // -100 to 200 (raw value)
  double coneAngle, // 10-100 degrees
  double intensity, // 0.0-10.0
  double backgroundIntensity, // 0.0-1.0
  double falloff, // 0.1-5.0
) {
  print("DEBUG: _applyConeSpotlight");

  final processed = img.copyResize(image, width: width, height: height);

  // Calculate surface normals from depth map
  final normals = calculateSurfaceNormals(depth, width, height);

  // Convert normalized positions to 3D vectors
  final target = Vector3D.fromNormalized(targetX, targetY, targetZ, width, height);
  
  // Normalize light position from -100 to 200 range to 0.0-1.0 for Vector3D
  // Map -100 to 0.0 and 200 to 1.0
  final normalizedLightX = ((lightX + 100) / 300).clamp(0.0, 1.0);
  final normalizedLightY = ((lightY + 100) / 300).clamp(0.0, 1.0);
  final normalizedLightZ = ((lightZ + 100) / 300).clamp(0.0, 1.0);
  final light = Vector3D.fromNormalized(normalizedLightX, normalizedLightY, normalizedLightZ, width, height);

  // Calculate spot direction (from light to target)
  final spotDirection = (target - light).normalized();

  // Convert cone angle from degrees to radians
  final halfConeAngleRad = (coneAngle * 0.5 * math.pi / 180.0);
  final cosHalfAngle = math.cos(halfConeAngleRad);

  // Calculate intensity and ambient multipliers
  final spotMult = intensity.clamp(0.0, 10.0);
  final bgMult = backgroundIntensity.clamp(0.0, 1.0);

  // Process each pixel
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final depthValue = depth[idx].clamp(0.0, 1.0);

      // Create 3D position for this pixel
      final pixelPos = Vector3D.fromNormalized(
        x / width,
        y / height,
        depthValue,
        width,
        height,
      );

      // Calculate light direction (from light to pixel)
      final lightDir = (pixelPos - light).normalized();

      // Calculate dot product to determine if pixel is within cone
      final dotProduct = lightDir.dot(spotDirection);

      // Check if pixel is within cone (dot product >= cos(half angle))
      double coneMask = 0.0;
      if (dotProduct >= cosHalfAngle) {
        // Pixel is within cone - use smooth step for soft edges
        final edge0 = cosHalfAngle;
        final edge1 = cosHalfAngle + (1.0 - cosHalfAngle) * 0.3; // 30% transition zone
        coneMask = smoothStep(edge0, edge1, dotProduct);
      }

      // Calculate diffuse shading using surface normal
      final normal = normals[idx];
      final normalDotLight = normal.dot(lightDir).clamp(0.0, 1.0);
      final diffuse = normalDotLight;

      // Apply falloff attenuation
      final distance = (pixelPos - light).magnitude();
      final maxDistance = math.sqrt(width * width + height * height + 255 * 255);
      final normalizedDistance = (distance / maxDistance).clamp(0.0, 1.0);
      final attenuation = math.pow(1.0 - normalizedDistance, falloff).clamp(0.0, 1.0);

      // Combine: diffuse × cone × intensity × attenuation + ambient
      final lighting = (diffuse * coneMask * spotMult * attenuation + bgMult).clamp(0.0, 10.0);

      // Apply to pixel
      final px = processed.getPixel(x, y);
      final r = ((px.r.toInt() * lighting).clamp(0.0, 255.0)).round();
      final g = ((px.g.toInt() * lighting).clamp(0.0, 255.0)).round();
      final b = ((px.b.toInt() * lighting).clamp(0.0, 255.0)).round();

      processed.setPixel(x, y, img.ColorRgb8(r, g, b));
    }
  }

  return processed;
}

/// Simple box blur implementation for edge softness
/// Optimized to prevent performance issues on large images
Float32List _applyBoxBlur(
  Float32List mask,
  int width,
  int height,
  int blurRadius,
) {
  if (blurRadius <= 0) return mask;

  // Limit radius based on image size to prevent performance issues
  // For large images, use smaller radius
  final maxRadius = math.min(20, math.min(width, height) ~/ 20);
  final radius = blurRadius.clamp(1, maxRadius);

  // If radius is too small or image is too large, skip blur or use minimal blur
  if (radius <= 0 || width * height > 1000000) {
    // For very large images, use a simple approximation or skip blur
    if (width * height > 2000000) {
      return mask; // Skip blur for very large images
    }
  }

  final blurred = Float32List(mask.length);

  // Optimized box blur: process in chunks to reduce memory pressure
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      double sum = 0.0;
      int count = 0;

      // Box blur: average values in radius x radius box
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

/// ------------------------------------------------------------
/// ZONE LIGHTING
/// ------------------------------------------------------------

/// Visualize zone configuration with green overlay
img.Image _visualizeZoneConfiguration(
  img.Image image,
  Float32List depthMap,
  int width,
  int height,
  double zoneCenter, // 0.0-1.0
  double zoneBandwidth, // 0.05-0.8
  double?
  zoneAngle, // Rotation angle in degrees (0-360, null or 0 = no rotation)
  double? zoneTapX, // Normalized X coordinate of tap point (0.0-1.0)
  double? zoneTapY, // Normalized Y coordinate of tap point (0.0-1.0)
) {
  print("DEBUG: _visualizeZoneConfiguration");
  print(
    "Zone center: $zoneCenter, bandwidth: $zoneBandwidth, angle: $zoneAngle",
  );

  final result = img.copyResize(image, width: width, height: height);

  // Get normalized region masks for proper zone visualization
  // Use rotated masks if angle is provided
  List<Float32List> masks;
  if (zoneAngle != null &&
      zoneAngle != 0.0 &&
      zoneTapX != null &&
      zoneTapY != null) {
    masks = _createRotatedZoneMasks(
      depthMap,
      width,
      height,
      zoneCenter,
      zoneBandwidth,
      zoneAngle,
      zoneTapX,
      zoneTapY,
      5.0, // transition sharpness
    );
  } else {
    masks = _createNormalizedRegionMasks(
      depthMap,
      width,
      height,
      zoneCenter,
      zoneBandwidth,
      5.0, // transition sharpness
    );
  }

  final farMask = masks[0]; // Back/Far zone
  final centerMask = masks[1]; // Center zone
  final nearMask = masks[2]; // Fore/Near zone

  // Color definitions
  const overlayAlpha =
      0.5; // Semi-transparent overlay (increased for better visibility)
  const redR = 255; // Far/Back zone - Red
  const redG = 0;
  const redB = 0;
  const greenR = 0; // Center zone - Green
  const greenG = 255;
  const greenB = 0;
  const blueR = 0; // Near/Fore zone - Blue
  const blueG = 0;
  const blueB = 255;

  // Apply color overlays to each zone
  // Use mask values directly for visualization (works for both standard and rotated zones)
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final px = result.getPixel(x, y);

      // Original pixel color
      double r = px.r.toDouble();
      double g = px.g.toDouble();
      double b = px.b.toDouble();

      // Get mask values for each zone
      final farMaskVal = farMask[idx];
      final centerMaskVal = centerMask[idx];
      final nearMaskVal = nearMask[idx];

      // Apply overlays based on mask values (masks are normalized and sum to 1.0)
      // Blend colors based on mask weights
      if (farMaskVal > 0.01) {
        final intensity = (farMaskVal * overlayAlpha).clamp(0.0, overlayAlpha);
        r = (r * (1.0 - intensity) + redR * intensity);
        g = (g * (1.0 - intensity) + redG * intensity);
        b = (b * (1.0 - intensity) + redB * intensity);
      }

      if (centerMaskVal > 0.01) {
        final intensity = (centerMaskVal * overlayAlpha).clamp(
          0.0,
          overlayAlpha,
        );
        r = (r * (1.0 - intensity) + greenR * intensity);
        g = (g * (1.0 - intensity) + greenG * intensity);
        b = (b * (1.0 - intensity) + greenB * intensity);
      }

      if (nearMaskVal > 0.01) {
        final intensity = (nearMaskVal * overlayAlpha).clamp(0.0, overlayAlpha);
        r = (r * (1.0 - intensity) + blueR * intensity);
        g = (g * (1.0 - intensity) + blueG * intensity);
        b = (b * (1.0 - intensity) + blueB * intensity);
      }

      result.setPixel(
        x,
        y,
        img.ColorRgb8(
          r.round().clamp(0, 255),
          g.round().clamp(0, 255),
          b.round().clamp(0, 255),
        ),
      );
    }
  }

  return result;
}

/// Create normalized region masks (far, center, near) that sum to 1.0
/// Based on create_normalized_region_masks from depth_rotating.py
List<Float32List> _createNormalizedRegionMasks(
  Float32List depthMap,
  int width,
  int height,
  double zoneCenter, // 0.0-1.0
  double zoneBandwidth, // 0.05-0.8
  double transitionSharpness, // 5.0
) {
  final farMask = Float32List(width * height);
  final centerMask = Float32List(width * height);
  final nearMask = Float32List(width * height);

  // Calculate zone boundaries
  final centerStart = math.max(0.0, zoneCenter - zoneBandwidth / 2.0);
  final centerEnd = math.min(1.0, zoneCenter + zoneBandwidth / 2.0);

  // IMPROVED: Calculate ALL three masks for EVERY pixel (like Python reference)
  // This creates natural diffusion because masks overlap everywhere
  // Python reference: lines 134-155 - all masks calculated for all pixels
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final depth = depthMap[idx].clamp(0.0, 1.0);

      // Far zone mask (sigmoid falloff from far to center_start)
      // Python reference: line 136-139
      // Calculate for ALL pixels to allow diffusion
      if (centerStart > 0.0) {
        final farDistance = (depth - centerStart) / (centerStart + 0.001);
        farMask[idx] = 1.0 / (1.0 + math.exp(transitionSharpness * (farDistance - 0.5)));
        farMask[idx] = farMask[idx].clamp(0.0, 1.0);
      } else {
        // No far region if centerStart is 0
        farMask[idx] = 0.0;
      }

      // Center zone mask (Gaussian peak around zone_center)
      // Python reference: line 143-146
      // Calculate for ALL pixels - Gaussian naturally extends beyond boundaries
      final depthDistance = (depth - zoneCenter).abs() / (zoneBandwidth / 2.0 + 0.001);
      centerMask[idx] = math.exp(-((depthDistance * depthDistance) * transitionSharpness / 2.0));
      centerMask[idx] = centerMask[idx].clamp(0.0, 1.0);

      // Near zone mask (sigmoid onset from center_end to near)
      // Python reference: line 150-153
      // Calculate for ALL pixels to allow diffusion
      if (centerEnd < 1.0) {
        final nearDistance = (depth - centerEnd) / ((1.0 - centerEnd) + 0.001);
        nearMask[idx] = 1.0 / (1.0 + math.exp(-transitionSharpness * (nearDistance - 0.5)));
        nearMask[idx] = nearMask[idx].clamp(0.0, 1.0);
      } else {
        // No near region if centerEnd is 1.0
        nearMask[idx] = 0.0;
      }
    }
  }

  // Normalize weights so they sum to 1.0 (key for perfect blending)
  // Based on Python: total = far_mask + center_mask + near_mask + 1e-6
  for (int i = 0; i < width * height; i++) {
    final total = farMask[i] + centerMask[i] + nearMask[i] + 1e-6;
    farMask[i] = farMask[i] / total;
    centerMask[i] = centerMask[i] / total;
    nearMask[i] = nearMask[i] / total;
  }

  return [farMask, centerMask, nearMask];
}

/// Create rotated zone masks based on linear depth lighting algorithm
/// Based on apply_linear_depth_lighting from depth_rotating.py
List<Float32List> _createRotatedZoneMasks(
  Float32List depthMap,
  int width,
  int height,
  double zoneCenter, // 0.0-1.0 (depth at reference point)
  double zoneBandwidth, // 0.05-0.8 (thickness of the light plane)
  double angleDegrees, // 0-360 degrees
  double refX, // 0.0-1.0 (normalized X coordinate of reference point)
  double refY, // 0.0-1.0 (normalized Y coordinate of reference point)
  double transitionSharpness, // 5.0
) {
  final farMask = Float32List(width * height);
  final centerMask = Float32List(width * height);
  final nearMask = Float32List(width * height);

  // Convert reference point to pixel coordinates
  final xRefPx = (refX * width).round().clamp(0, width - 1);
  final yRefPx = (refY * height).round().clamp(0, height - 1);

  // Get Z value (depth) at reference point
  final zRef = depthMap[yRefPx * width + xRefPx].clamp(0.0, 1.0);

  // Get X value at reference point (normalized 0-1)
  final xRef = refX;

  // Calculate line equation: Ax + Bz = C
  // Based on Python: A = -sin(theta_rad), B = cos(theta_rad)
  final thetaRad = angleDegrees * math.pi / 180.0;
  final A = -math.sin(thetaRad);
  final B = math.cos(thetaRad);
  final C = A * xRef + B * zRef;

  print(
    "DEBUG: Rotated zone - Angle: $angleDegrees°, Point: ($xRef, $zRef), Equation: ${A.toStringAsFixed(3)}x + ${B.toStringAsFixed(3)}z = ${C.toStringAsFixed(3)}",
  );

  // Convert bandwidth to thickness (similar to Python thickness parameter)
  // zoneBandwidth is 0.05-0.8, map to thickness for distance calculation
  final thicknessNorm = zoneBandwidth;

  // Calculate distance from line for each pixel and create masks
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final depth = depthMap[idx].clamp(0.0, 1.0);

      // Convert pixel coordinates to normalized X (0-1)
      final xNorm = x / width;

      // Calculate distance from the line Ax + Bz - C = 0
      final numerator = (A * xNorm + B * depth - C).abs();
      final denominator = math.sqrt(A * A + B * B + 1e-6);
      final distance = numerator / denominator;
      final absDistance = distance; // Absolute distance for mask calculations

      // IMPROVED: Calculate ALL three masks for EVERY pixel to allow diffusion
      // Center mask: Gaussian peak around the line
      final sigma = thicknessNorm / (transitionSharpness * 0.5 + 1e-6);
      final maskValue = math.exp(-(distance * distance) / (2 * sigma * sigma));
      centerMask[idx] = maskValue.clamp(0.0, 1.0);

      // Calculate signed distance to determine which side of line (for far/near)
      final signedDistance = (A * xNorm + B * depth - C) / denominator;
      final centerThreshold = thicknessNorm / 2.0; // Half the bandwidth

      // Far mask: sigmoid falloff from far side to center
      // Calculate for ALL pixels to allow diffusion
      if (signedDistance < 0) {
        // On far side of line
        final farDistance = (absDistance - centerThreshold) / (centerThreshold + 0.001);
        // Use sigmoid for smooth falloff
        farMask[idx] = 1.0 / (1.0 + math.exp(transitionSharpness * (farDistance - 0.5)));
        farMask[idx] = farMask[idx].clamp(0.0, 1.0);
      } else {
        // On near side, far mask should be minimal but not zero for diffusion
        final farDistance = absDistance / (centerThreshold + 0.001);
        farMask[idx] = math.exp(-(farDistance * farDistance) * transitionSharpness);
        farMask[idx] = (farMask[idx] * 0.1).clamp(0.0, 0.2); // Small but non-zero for diffusion
      }

      // Near mask: sigmoid onset from center to near side
      // Calculate for ALL pixels to allow diffusion
      if (signedDistance > 0) {
        // On near side of line
        final nearDistance = (absDistance - centerThreshold) / (centerThreshold + 0.001);
        // Use sigmoid for smooth onset
        nearMask[idx] = 1.0 / (1.0 + math.exp(-transitionSharpness * (nearDistance - 0.5)));
        nearMask[idx] = nearMask[idx].clamp(0.0, 1.0);
      } else {
        // On far side, near mask should be minimal but not zero for diffusion
        final nearDistance = absDistance / (centerThreshold + 0.001);
        nearMask[idx] = math.exp(-(nearDistance * nearDistance) * transitionSharpness);
        nearMask[idx] = (nearMask[idx] * 0.1).clamp(0.0, 0.2); // Small but non-zero for diffusion
      }
    }
  }

  // Normalize weights so they sum to 1.0 (key for perfect blending)
  for (int i = 0; i < width * height; i++) {
    final total = farMask[i] + centerMask[i] + nearMask[i] + 1e-6;
    farMask[i] = farMask[i] / total;
    centerMask[i] = centerMask[i] / total;
    nearMask[i] = nearMask[i] / total;
  }

  return [farMask, centerMask, nearMask];
}

/// Apply zone adjustments (brightness, contrast, tint, warmth) to image
img.Image _applyZoneAdjustments(
  img.Image image,
  Float32List mask,
  int width,
  int height,
  double brightness, // -1.0 to 1.0 (maps from -100 to 100)
  double contrast, // -1.0 to 1.0
  double tint, // -1.0 to 1.0
  double warmth, // -1.0 to 1.0
) {
  final result = img.copyResize(image, width: width, height: height);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      final maskVal = mask[idx];

      if (maskVal <= 0.0) continue; // Skip if mask is zero

      final px = result.getPixel(x, y);

      // Normalize to [0, 1]
      double r = px.r / 255.0;
      double g = px.g / 255.0;
      double b = px.b / 255.0;

      // Apply brightness (gamma/power)
      if (brightness != 0.0) {
        final gamma =
            1.0 - (brightness / 2.0); // Map -1.0 to 1.0 to gamma 0.5 to 1.5
        final gammaClamped = gamma.clamp(0.2, 5.0);
        r = math.pow(r, gammaClamped).toDouble();
        g = math.pow(g, gammaClamped).toDouble();
        b = math.pow(b, gammaClamped).toDouble();
      }

      // Apply contrast
      if (contrast != 0.0) {
        final cFactor = 1.0 + contrast;
        r = ((r - 0.5) * cFactor + 0.5).clamp(0.0, 1.0);
        g = ((g - 0.5) * cFactor + 0.5).clamp(0.0, 1.0);
        b = ((b - 0.5) * cFactor + 0.5).clamp(0.0, 1.0);
      }

      // Apply tint (green-magenta shift in RGB)
      if (tint != 0.0) {
        final tintShift = tint * 0.3; // Scale to reasonable range
        r = (r + tintShift).clamp(0.0, 1.0);
        b = (b + tintShift).clamp(0.0, 1.0);
        g = (g - tintShift * 0.5).clamp(0.0, 1.0); // Green opposite
      }

      // Apply warmth (blue-yellow shift in RGB)
      if (warmth != 0.0) {
        final warmthShift = warmth * 0.3;
        r = (r + warmthShift * 0.5).clamp(0.0, 1.0);
        g = (g + warmthShift * 0.3).clamp(0.0, 1.0);
        b = (b - warmthShift).clamp(0.0, 1.0); // Blue opposite
      }

      // Return fully adjusted pixel (no internal blending)
      // Blending will be done in _applyZoneLighting using normalized masks
      result.setPixel(
        x,
        y,
        img.ColorRgb8(
          (r.clamp(0.0, 1.0) * 255).round(),
          (g.clamp(0.0, 1.0) * 255).round(),
          (b.clamp(0.0, 1.0) * 255).round(),
        ),
      );
    }
  }

  return result;
}

/// Main zone lighting function
img.Image _applyZoneLighting(
  img.Image image,
  Float32List depthMap,
  int width,
  int height,
  double zoneCenter, // 0.0-1.0
  double zoneBandwidth, // 0.05-0.8
  double?
  zoneAngle, // Rotation angle in degrees (0-360, null or 0 = no rotation)
  double? zoneTapX, // Normalized X coordinate of tap point (0.0-1.0)
  double? zoneTapY, // Normalized Y coordinate of tap point (0.0-1.0)
  double centerBrightness,
  double centerContrast,
  double centerTint,
  double centerWarmth,
  double farBrightness,
  double farContrast,
  double farTint,
  double farWarmth,
  double nearBrightness,
  double nearContrast,
  double nearTint,
  double nearWarmth,
) {
  print("DEBUG: _applyZoneLighting");
  print(
    "Zone center: $zoneCenter, bandwidth: $zoneBandwidth, angle: $zoneAngle",
  );

  // Create normalized masks - use rotated logic if angle is provided
  List<Float32List> masks;
  if (zoneAngle != null &&
      zoneAngle != 0.0 &&
      zoneTapX != null &&
      zoneTapY != null) {
    // Use rotated zone mask based on linear depth lighting
    masks = _createRotatedZoneMasks(
      depthMap,
      width,
      height,
      zoneCenter,
      zoneBandwidth,
      zoneAngle,
      zoneTapX,
      zoneTapY,
      5.0, // transition sharpness
    );
  } else {
    // Use standard depth-based zone masks
    masks = _createNormalizedRegionMasks(
      depthMap,
      width,
      height,
      zoneCenter,
      zoneBandwidth,
      5.0, // transition sharpness
    );
  }

  final farMask = masks[0];
  final centerMask = masks[1];
  final nearMask = masks[2];

  // Apply stronger blur to masks for smoother transitions
  // Multiple passes of blur for extra smoothness (like spotlight uses heavy blur)
  final maskBlurRadius = 5; // Increased blur radius for smoother transitions
  var blurredFarMask = _applyBoxBlur(farMask, width, height, maskBlurRadius);
  var blurredCenterMask = _applyBoxBlur(centerMask, width, height, maskBlurRadius);
  var blurredNearMask = _applyBoxBlur(nearMask, width, height, maskBlurRadius);
  
  // Apply second pass of lighter blur for extra smoothness
  blurredFarMask = _applyBoxBlur(blurredFarMask, width, height, 3);
  blurredCenterMask = _applyBoxBlur(blurredCenterMask, width, height, 3);
  blurredNearMask = _applyBoxBlur(blurredNearMask, width, height, 3);
  
  // Re-normalize masks after blurring to maintain sum-to-1.0 property
  // This is critical for perfect blending
  for (int i = 0; i < width * height; i++) {
    final total = blurredFarMask[i] + blurredCenterMask[i] + blurredNearMask[i] + 1e-6;
    farMask[i] = blurredFarMask[i] / total;
    centerMask[i] = blurredCenterMask[i] / total;
    nearMask[i] = blurredNearMask[i] / total;
  }
  
  // Apply sigmoid transformation to masks for S-curve transitions
  // Based on Python reference: apply_sigmoid_blend (line 1192)
  // This creates smoother, more natural blending at mask edges
  final sigmoidSharpness = 2.0; // Lower = smoother transitions (reduced from 3.0 for extra smoothness)
  for (int i = 0; i < width * height; i++) {
    // Sigmoid formula: 1 / (1 + exp(-k * (x - 0.5) * 2))
    // Creates S-curve that starts slow, accelerates in middle, then slows at end
    farMask[i] = 1.0 / (1.0 + math.exp(-sigmoidSharpness * (farMask[i] - 0.5) * 2));
    centerMask[i] = 1.0 / (1.0 + math.exp(-sigmoidSharpness * (centerMask[i] - 0.5) * 2));
    nearMask[i] = 1.0 / (1.0 + math.exp(-sigmoidSharpness * (nearMask[i] - 0.5) * 2));
    
    // Clamp to [0, 1]
    farMask[i] = farMask[i].clamp(0.0, 1.0);
    centerMask[i] = centerMask[i].clamp(0.0, 1.0);
    nearMask[i] = nearMask[i].clamp(0.0, 1.0);
  }
  
  // Re-normalize after sigmoid transformation
  for (int i = 0; i < width * height; i++) {
    final total = farMask[i] + centerMask[i] + nearMask[i] + 1e-6;
    farMask[i] = farMask[i] / total;
    centerMask[i] = centerMask[i] / total;
    nearMask[i] = nearMask[i] / total;
  }

  // Store original image (unmodified copy)
  final originalImage = img.copyResize(image, width: width, height: height);
  img.Image result = img.copyResize(image, width: width, height: height);

  // FIX: Apply all adjustments to ORIGINAL image separately
  // Then blend all three together in one pass for perfect blending
  
  // Apply far adjustments to original
  img.Image? farAdjusted;
  if (farBrightness != 0.0 ||
      farContrast != 0.0 ||
      farTint != 0.0 ||
      farWarmth != 0.0) {
    farAdjusted = _applyZoneAdjustments(
      originalImage,  // Use original, not result
      farMask,
      width,
      height,
      farBrightness,
      farContrast,
      farTint,
      farWarmth,
    );
  }

  // Apply center adjustments to original
  img.Image? centerAdjusted;
  if (centerBrightness != 0.0 ||
      centerContrast != 0.0 ||
      centerTint != 0.0 ||
      centerWarmth != 0.0) {
    centerAdjusted = _applyZoneAdjustments(
      originalImage,  // Use original, not result
      centerMask,
      width,
      height,
      centerBrightness,
      centerContrast,
      centerTint,
      centerWarmth,
    );
  }

  // Apply near adjustments to original
  img.Image? nearAdjusted;
  if (nearBrightness != 0.0 ||
      nearContrast != 0.0 ||
      nearTint != 0.0 ||
      nearWarmth != 0.0) {
    nearAdjusted = _applyZoneAdjustments(
      originalImage,  // Use original, not result
      nearMask,
      width,
      height,
      nearBrightness,
      nearContrast,
      nearTint,
      nearWarmth,
    );
  }

  // IMPROVED BLENDING: Blend all three adjusted regions together in one pass
  // Based on Python reference: apply_multi_region_adjustments (lines 1115-1130)
  // Since masks are normalized (sum to 1.0), we can blend perfectly
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      
      final origPx = originalImage.getPixel(x, y);
      
      // Get pixel from each adjusted region (or use original if not adjusted)
      final farPx = farAdjusted?.getPixel(x, y) ?? origPx;
      final centerPx = centerAdjusted?.getPixel(x, y) ?? origPx;
      final nearPx = nearAdjusted?.getPixel(x, y) ?? origPx;
      
      // Calculate mask sum and remaining mask (areas not covered by any mask)
      // Python reference: line 1117-1118
      final maskSum = farMask[idx] + centerMask[idx] + nearMask[idx];
      final remainingMask = (1.0 - maskSum).clamp(0.0, 1.0);
      
      // Weighted combination: each region contributes according to its mask weight
      // Python reference: line 1126-1130
      // Include remaining_mask for areas not fully covered
      // The masks have been sigmoid-transformed for smooth S-curve transitions
      final r = (farPx.r / 255.0) * farMask[idx] +
                (centerPx.r / 255.0) * centerMask[idx] +
                (nearPx.r / 255.0) * nearMask[idx] +
                (origPx.r / 255.0) * remainingMask;
      final g = (farPx.g / 255.0) * farMask[idx] +
                (centerPx.g / 255.0) * centerMask[idx] +
                (nearPx.g / 255.0) * nearMask[idx] +
                (origPx.g / 255.0) * remainingMask;
      final b = (farPx.b / 255.0) * farMask[idx] +
                (centerPx.b / 255.0) * centerMask[idx] +
                (nearPx.b / 255.0) * nearMask[idx] +
                (origPx.b / 255.0) * remainingMask;

      result.setPixel(
        x,
        y,
        img.ColorRgb8(
          (r.clamp(0.0, 1.0) * 255).round(),
          (g.clamp(0.0, 1.0) * 255).round(),
          (b.clamp(0.0, 1.0) * 255).round(),
        ),
      );
    }
  }

  return result;
}

/// ------------------------------------------------------------
/// FOCUS MASK (Depth Visual, Bokeh)
/// ------------------------------------------------------------
img.Image _applyFocusMask(
  img.Image image,
  Float32List depth,
  int width,
  int height,
  String feature,
  double sliderValue,
) {
  print("DEBUG: _applyFocusMask");

  final processed = img.copyResize(image, width: width, height: height);
  final intensity = sliderValue.clamp(0, 1);

  switch (feature) {
    case "Depth":
      // Depth visualization overlay
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final idx = y * width + x;
          final d = depth[idx].clamp(0.0, 1.0);

          final px = processed.getPixel(x, y);

          final nr =
              (px.r.toInt() * (1 - intensity * 0.3) +
                      (d * 255) * intensity * 0.3)
                  .round();
          final ng =
              (px.g.toInt() * (1 - intensity * 0.3) +
                      (d * 255) * intensity * 0.3)
                  .round();
          final nb =
              (px.b.toInt() * (1 - intensity * 0.3) + 255 * intensity * 0.3)
                  .round();

          processed.setPixel(x, y, img.ColorRgb8(nr, ng, nb));
        }
      }
      break;

    case "Bokeh":
      // Blur background pixels (depth < 0.5 threshold)
      final depthThreshold = 0.5;
      for (int y = 1; y < height - 1; y++) {
        for (int x = 1; x < width - 1; x++) {
          final idx = y * width + x;
          if (depth[idx] < depthThreshold) {
            int rs = 0, gs = 0, bs = 0, cnt = 0;

            // 3×3 window blur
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

    default:
      print("DEBUG: No special processing for '$feature'");
  }

  return processed;
}
