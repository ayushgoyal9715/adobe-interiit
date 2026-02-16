import 'dart:typed_data';
import 'vector3d.dart';

/// Calculate surface normals from depth map
/// Returns a list of normalized 3D vectors representing surface normals
List<Vector3D> calculateSurfaceNormals(
  Float32List depthMap,
  int width,
  int height,
) {
  final normals = <Vector3D>[];
  
  // Calculate gradients
  final gradients = calculateGradient(depthMap, width, height);
  final zx = gradients[0]; // X gradient (horizontal) - List<List<double>>
  final zy = gradients[1]; // Y gradient (vertical) - List<List<double>>

  // Normal Z component (adjust for depth intensity)
  // Higher values make the normal more vertical
  const normalZ = 0.5;

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      // Get gradients at this pixel
      final dzdx = zx[y][x];
      final dzdy = zy[y][x];

      // Create normal vector from gradients
      // Normals point "up" (away from surface)
      // Negative gradients because surface facing away from viewer
      final normal = Vector3D(-dzdx, -dzdy, normalZ);
      
      // Normalize the normal vector
      normals.add(normal.normalized());
    }
  }

  return normals;
}

/// Smooth step function for soft cone edges
/// Returns value between 0 and 1 based on smooth interpolation
double smoothStep(double edge0, double edge1, double x) {
  final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
  return t * t * (3.0 - 2.0 * t);
}

/// Linear interpolation
double lerp(double a, double b, double t) {
  return a + (b - a) * t.clamp(0.0, 1.0);
}
