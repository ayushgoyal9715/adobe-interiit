import 'dart:math' as math;
import 'dart:typed_data';

/// 3D Vector utility class for spotlight calculations
class Vector3D {
  final double x;
  final double y;
  final double z;

  const Vector3D(this.x, this.y, this.z);

  /// Create vector from normalized coordinates and depth
  factory Vector3D.fromNormalized(
    double xNorm,
    double yNorm,
    double zNorm,
    int width,
    int height,
  ) {
    return Vector3D(
      xNorm * width,
      yNorm * height,
      zNorm * 255.0, // Scale depth to 0-255 range
    );
  }

  /// Subtract two vectors
  Vector3D operator -(Vector3D other) {
    return Vector3D(x - other.x, y - other.y, z - other.z);
  }

  /// Add two vectors
  Vector3D operator +(Vector3D other) {
    return Vector3D(x + other.x, y + other.y, z + other.z);
  }

  /// Multiply vector by scalar
  Vector3D operator *(double scalar) {
    return Vector3D(x * scalar, y * scalar, z * scalar);
  }

  /// Dot product
  double dot(Vector3D other) {
    return x * other.x + y * other.y + z * other.z;
  }

  /// Cross product
  Vector3D cross(Vector3D other) {
    return Vector3D(
      y * other.z - z * other.y,
      z * other.x - x * other.z,
      x * other.y - y * other.x,
    );
  }

  /// Magnitude (length) of vector
  double magnitude() {
    return math.sqrt(x * x + y * y + z * z);
  }

  /// Normalize vector to unit length
  Vector3D normalized() {
    final mag = magnitude();
    if (mag < 1e-6) {
      return Vector3D(0, 0, 1); // Default to pointing in +Z direction
    }
    return Vector3D(x / mag, y / mag, z / mag);
  }

  /// Calculate distance between two points
  static double distance(Vector3D a, Vector3D b) {
    return (a - b).magnitude();
  }

  @override
  String toString() => 'Vector3D($x, $y, $z)';
}

/// Calculate gradient of a 2D array using central differences
/// Returns [zx, zy] where zx is list of lists (height x width) for X gradient
/// and zy is list of lists (height x width) for Y gradient
List<List<List<double>>> calculateGradient(
  Float32List depthMap,
  int width,
  int height,
) {
  final zx = List.generate(height, (_) => List.filled(width, 0.0));
  final zy = List.generate(height, (_) => List.filled(width, 0.0));

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      
      // X gradient (horizontal)
      if (x == 0) {
        // Left edge: forward difference
        final rightIdx = y * width + (x + 1);
        zx[y][x] = depthMap[rightIdx] - depthMap[idx];
      } else if (x == width - 1) {
        // Right edge: backward difference
        final leftIdx = y * width + (x - 1);
        zx[y][x] = depthMap[idx] - depthMap[leftIdx];
      } else {
        // Central difference
        final leftIdx = y * width + (x - 1);
        final rightIdx = y * width + (x + 1);
        zx[y][x] = (depthMap[rightIdx] - depthMap[leftIdx]) / 2.0;
      }

      // Y gradient (vertical)
      if (y == 0) {
        // Top edge: forward difference
        final bottomIdx = (y + 1) * width + x;
        zy[y][x] = depthMap[bottomIdx] - depthMap[idx];
      } else if (y == height - 1) {
        // Bottom edge: backward difference
        final topIdx = (y - 1) * width + x;
        zy[y][x] = depthMap[idx] - depthMap[topIdx];
      } else {
        // Central difference
        final topIdx = (y - 1) * width + x;
        final bottomIdx = (y + 1) * width + x;
        zy[y][x] = (depthMap[bottomIdx] - depthMap[topIdx]) / 2.0;
      }
    }
  }

  return <List<List<double>>>[zx, zy];
}
