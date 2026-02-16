import 'dart:typed_data';
import 'dart:math' as math;

/// Helper to describe depth structure for debugging
String _describeDepthStructure(dynamic obj, {int depth = 0, int maxDepth = 5}) {
  if (depth > maxDepth) return '...';
  if (obj is List) {
    if (obj.isEmpty) return '[]';
    final firstType = obj[0].runtimeType;
    if (obj.length > 1) {
      return 'List<${firstType}>[${obj.length}]';
    }
    return 'List<${firstType}>[${obj.length}] -> ${_describeDepthStructure(obj[0], depth: depth + 1)}';
  }
  return obj.runtimeType.toString();
}

/// Recursively flatten nested depth structures
void _flattenDepthStructure(dynamic obj, List<double> result) {
  if (obj is List) {
    for (final item in obj) {
      _flattenDepthStructure(item, result);
    }
  } else if (obj is double || obj is int) {
    result.add(obj.toDouble());
  } else {
    throw Exception('Cannot flatten depth structure: ${obj.runtimeType}');
  }
}

class DepthZones {
  Float32List foreground;
  Float32List midground;
  Float32List background;
  double fgThreshold;
  double mgThreshold;

  DepthZones(this.foreground, this.midground, this.background, this.fgThreshold, this.mgThreshold);
}

/// Create sigmoid-based zone mask for smooth S-curve transitions
/// Used for far (background) and near (foreground) zones
Float32List createSigmoidZoneMask(
  Float32List depth,
  int width,
  int height,
  double boundary,
  bool isFarZone, // true for far zone, false for near zone
  double transitionSharpness,
) {
  final mask = Float32List(depth.length);
  
  for (int i = 0; i < depth.length; i++) {
    final d = depth[i];
    double distance;
    
    if (isFarZone) {
      // Far zone: depth < boundary, sigmoid falloff
      if (boundary > 0.0) {
        distance = (d - boundary) / (boundary + 0.001);
        mask[i] = 1.0 / (1.0 + math.exp(transitionSharpness * (distance - 0.5)));
      } else {
        mask[i] = 0.0;
      }
    } else {
      // Near zone: depth > boundary, sigmoid onset
      if (boundary < 1.0) {
        distance = (d - boundary) / ((1.0 - boundary) + 0.001);
        mask[i] = 1.0 / (1.0 + math.exp(-transitionSharpness * (distance - 0.5)));
      } else {
        mask[i] = 0.0;
      }
    }
    
    mask[i] = mask[i].clamp(0.0, 1.0);
  }
  
  return mask;
}

/// Create Gaussian-based zone mask for smooth bell curve transitions
/// Used for center (midground) zone
Float32List createGaussianZoneMask(
  Float32List depth,
  int width,
  int height,
  double zoneCenter,
  double bandwidth,
  double transitionSharpness,
) {
  final mask = Float32List(depth.length);
  final halfBandwidth = bandwidth / 2.0;
  
  for (int i = 0; i < depth.length; i++) {
    final d = depth[i];
    final depthDistance = (d - zoneCenter).abs() / (halfBandwidth + 0.001);
    mask[i] = math.exp(-((depthDistance * depthDistance) * transitionSharpness / 2.0));
    mask[i] = mask[i].clamp(0.0, 1.0);
  }
  
  return mask;
}

/// Create normalized region masks using sigmoid/Gaussian transitions
/// Matches Python's create_normalized_region_masks function
DepthZones createNormalizedRegionMasks(
  Float32List depth,
  int width,
  int height,
  double centerPosition,
  double centerWidth, {
  double transitionSharpness = 5.0,
}) {
  // Normalize inputs (centerPosition and centerWidth are 0-1, convert to depth space)
  final zoneCenter = centerPosition.clamp(0.0, 1.0);
  final bandwidth = centerWidth.clamp(0.0, 1.0);
  
  // Calculate zone boundaries
  final centerStart = (zoneCenter - bandwidth / 2.0).clamp(0.0, 1.0);
  final centerEnd = (zoneCenter + bandwidth / 2.0).clamp(0.0, 1.0);
  
  // Create zone masks using sigmoid/Gaussian transitions
  // Far zone (background): sigmoid falloff from far to center_start
  final farMask = createSigmoidZoneMask(
    depth,
    width,
    height,
    centerStart,
    true, // isFarZone
    transitionSharpness,
  );
  
  // Center zone (midground): Gaussian peak around zone_center
  final centerMask = createGaussianZoneMask(
    depth,
    width,
    height,
    zoneCenter,
    bandwidth,
    transitionSharpness,
  );
  
  // Near zone (foreground): sigmoid onset from center_end to near
  final nearMask = createSigmoidZoneMask(
    depth,
    width,
    height,
    centerEnd,
    false, // isNearZone
    transitionSharpness,
  );
  
  // Normalize masks so they sum to 1.0 at each pixel (critical for natural blending)
  final normalizedFg = Float32List(depth.length);
  final normalizedMg = Float32List(depth.length);
  final normalizedBg = Float32List(depth.length);
  
  for (int i = 0; i < depth.length; i++) {
    final total = farMask[i] + centerMask[i] + nearMask[i] + 1e-6;
    normalizedBg[i] = farMask[i] / total;      // Background = far
    normalizedMg[i] = centerMask[i] / total;    // Midground = center
    normalizedFg[i] = nearMask[i] / total;      // Foreground = near
  }
  
  // Return normalized zones (thresholds not used with this approach)
  return DepthZones(normalizedFg, normalizedMg, normalizedBg, 0.0, 0.0);
}

/// Segment depth into zones with adjustable thresholds
/// 
/// [centerPosition] - Controls where the midground center is (0.0 = all background, 1.0 = all foreground)
/// [centerWidth] - Controls the width of the midground zone (0.0 = no midground, 1.0 = all midground)
/// [smoothBorders] - If true, apply border smoothing to create soft transitions between zones
DepthZones segmentDepthZones(
  Float32List depth,
  int width,
  int height, {
  double thresholdForeground = 0.66,
  double thresholdMidground = 0.33,
  double centerPosition = 0.5,  // 0.0 to 1.0 - where the center zone is positioned
  double centerWidth = 0.33,     // 0.0 to 1.0 - width of the center zone
  bool smoothBorders = true,     // Apply border smoothing
}) {
  // Note: depth parameter is already typed as Float32List
  // This defensive check provides runtime safety but will never be true in practice
  
  // Verify depth is flat (not nested)
  try {
    final testValue = depth[0];
    if (testValue is List) {
      throw Exception('segmentDepthZones: depth appears to be nested! depth[0] is ${testValue.runtimeType}');
    }
  } catch (e) {
    if (e is Exception && e.toString().contains('nested')) {
      rethrow;
    }
    // If it's an index error, that's different
    throw Exception('segmentDepthZones: Cannot access depth[0]: $e');
  }
  
  print('DEBUG: segmentDepthZones - depth type: ${depth.runtimeType}, length: ${depth.length}');
  
  // CRITICAL: Ensure we have a flat list before processing
  // Even though depth is typed as Float32List, it might be nested at runtime
  List<double> flatDepthList;
  try {
    // Test access to ensure it's flat
    final testValue = depth[0];
    if (testValue is List) {
      print('ERROR: depth[0] is a List! depth is nested!');
      print('ERROR: depth structure: ${_describeDepthStructure(depth)}');
      throw Exception('depth parameter is nested, not flat');
    }
    // If we get here, depth is flat - convert to List<double>
    print('DEBUG: depth is flat, converting to List<double>');
    flatDepthList = depth.toList();
    print('DEBUG: flatDepthList type: ${flatDepthList.runtimeType}, length: ${flatDepthList.length}');
    if (flatDepthList.isNotEmpty) {
      print('DEBUG: flatDepthList[0] type: ${flatDepthList[0].runtimeType}, value: ${flatDepthList[0]}');
    }
  } catch (e) {
    if (e.toString().contains('nested')) {
      print('ERROR: Attempting to flatten nested depth structure...');
      // Try to flatten it
      flatDepthList = <double>[];
      _flattenDepthStructure(depth, flatDepthList);
      print('ERROR: Flattened depth length: ${flatDepthList.length}');
    } else {
      rethrow;
    }
  }
  
  final sorted = flatDepthList..sort();
  
  // Calculate thresholds based on center position and width
  // centerPosition: 0.0 = all background, 1.0 = all foreground
  // centerWidth: 0.0 = no midground, 1.0 = all midground
  final clampedCenterPos = centerPosition.clamp(0.0, 1.0);
  final clampedCenterWidth = centerWidth.clamp(0.0, 1.0);
  
  // Calculate midground center and bounds
  final midgroundCenter = clampedCenterPos;
  final halfWidth = clampedCenterWidth / 2.0;
  final midgroundStart = (midgroundCenter - halfWidth).clamp(0.0, 1.0);
  final midgroundEnd = (midgroundCenter + halfWidth).clamp(0.0, 1.0);
  
  // Convert to percentile indices
  final mgStartIdx = (sorted.length * midgroundStart).toInt().clamp(0, sorted.length - 1);
  final mgEndIdx = (sorted.length * midgroundEnd).toInt().clamp(0, sorted.length - 1);
  
  final mgStartTh = sorted[mgStartIdx];
  final mgEndTh = sorted[mgEndIdx];
  
  // Foreground is above midground end, background is below midground start
  final fgTh = mgEndTh;
  final bgTh = mgStartTh;

  final fg = Float32List(depth.length);
  final mg = Float32List(depth.length);
  final bg = Float32List(depth.length);

  for (int i = 0; i < depth.length; i++) {
    final d = depth[i];
    if (d > mgEndTh) {
      // Foreground: depth > midground end
      fg[i] = 1.0;
    } else if (d < mgStartTh) {
      // Background: depth < midground start
      bg[i] = 1.0;
    } else {
      // Midground: between start and end
      mg[i] = 1.0;
    }
  }

  // If smoothBorders is true, use sigmoid/Gaussian transitions (Python approach)
  // Otherwise, return binary zones
  if (smoothBorders) {
    return createNormalizedRegionMasks(
      depth,
      width,
      height,
      clampedCenterPos,
      clampedCenterWidth,
      transitionSharpness: 5.0,
    );
  }
  
  // Return binary zones (for backward compatibility)
  return DepthZones(fg, mg, bg, fgTh, bgTh);
}
