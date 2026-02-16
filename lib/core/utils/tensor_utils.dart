// Unified tensor utility functions for ONNX model operations
// Reduces duplication across services

import 'dart:typed_data';
import '../utils/onnxruntime_impl.dart' if (dart.library.html) '../utils/onnxruntime_stub.dart';
import 'package:image/image.dart' as img;

/// Extracts tensor data from an OrtValue
/// Returns a list of doubles
List<double> extractTensorData(OrtValue tensor) {
  try {
    if (tensor is OrtValueTensor) {
      final value = tensor.value;
      if (value is Float32List) return value.toList();
      if (value is List) return flattenList(value);
    }
    return [];
  } catch (e) {
    throw Exception('Failed to extract tensor data: $e');
  }
}

/// Flattens a nested list structure to a single list of doubles
List<double> flattenList(dynamic list) {
  final result = <double>[];
  if (list is List) {
    for (final item in list) {
      if (item is double || item is int) {
        result.add(item.toDouble());
      } else if (item is List) {
        result.addAll(flattenList(item));
      } else if (item is Float32List) {
        result.addAll(item.toList());
      }
    }
  }
  return result;
}

/// Preprocesses an image: normalizes to [0, 1] and converts HWC -> CHW
/// Returns flattened list in CHW format
List<double> preprocessImageHWCtoCHW(
  img.Image image, {
  bool normalize = true,
  List<double>? mean,
  List<double>? std,
}) {
  final height = image.height;
  final width = image.width;
  final result = <double>[];

  // Normalize to [0, 1] and convert HWC -> CHW
  for (int c = 0; c < 3; c++) {
    for (int h = 0; h < height; h++) {
      for (int w = 0; w < width; w++) {
        final pixel = image.getPixel(w, h);
        double value = 0.0;

        if (c == 0) {
          value = pixel.r.toDouble();
        } else if (c == 1) {
          value = pixel.g.toDouble();
        } else if (c == 2) {
          value = pixel.b.toDouble();
        }

        // Apply normalization
        if (normalize) {
          value = value / 255.0;
        }

        // Apply mean/std normalization if provided
        if (mean != null && std != null && c < mean.length && c < std.length) {
          value = (value - mean[c]) / std[c];
        }

        result.add(value);
      }
    }
  }

  return result;
}

/// Creates an ONNX input tensor from preprocessed image data
OrtValue createImageInputTensor(
  List<double> preprocessedData,
  List<int> shape,
) {
  return OrtValueTensor.createTensorWithDataList(
    Float32List.fromList(preprocessedData),
    shape,
  );
}
