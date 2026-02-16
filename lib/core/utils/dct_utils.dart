// DCT (Discrete Cosine Transform) utilities for blind watermarking
// Implements 2D DCT and IDCT for block-based image processing

import 'dart:math' as math;

/// Performs 2D DCT on a block
/// Input: block of size (blockSize x blockSize)
/// Returns: DCT coefficients as a 2D list
List<List<double>> dct2D(List<List<double>> block) {
  final blockSize = block.length;
  final result = List.generate(
    blockSize,
    (i) => List<double>.filled(blockSize, 0.0),
  );

  // Apply 1D DCT to each row
  for (int i = 0; i < blockSize; i++) {
    final row = block[i];
    final dctRow = dct1D(row);
    for (int j = 0; j < blockSize; j++) {
      result[i][j] = dctRow[j];
    }
  }

  // Apply 1D DCT to each column
  for (int j = 0; j < blockSize; j++) {
    final column = List.generate(blockSize, (i) => result[i][j]);
    final dctColumn = dct1D(column);
    for (int i = 0; i < blockSize; i++) {
      result[i][j] = dctColumn[i];
    }
  }

  return result;
}

/// Performs 2D IDCT (Inverse DCT) on a block
/// Input: DCT coefficients as a 2D list
/// Returns: reconstructed block
List<List<double>> idct2D(List<List<double>> dctBlock) {
  final blockSize = dctBlock.length;
  final result = List.generate(
    blockSize,
    (i) => List<double>.filled(blockSize, 0.0),
  );

  // Apply 1D IDCT to each column
  for (int j = 0; j < blockSize; j++) {
    final column = List.generate(blockSize, (i) => dctBlock[i][j]);
    final idctColumn = idct1D(column);
    for (int i = 0; i < blockSize; i++) {
      result[i][j] = idctColumn[i];
    }
  }

  // Apply 1D IDCT to each row
  for (int i = 0; i < blockSize; i++) {
    final row = List.generate(blockSize, (j) => result[i][j]);
    final idctRow = idct1D(row);
    for (int j = 0; j < blockSize; j++) {
      result[i][j] = idctRow[j];
    }
  }

  return result;
}

/// Performs 1D DCT
List<double> dct1D(List<double> data) {
  final n = data.length;
  final result = List<double>.filled(n, 0.0);

  for (int k = 0; k < n; k++) {
    double sum = 0.0;
    final ck = k == 0 ? 1.0 / math.sqrt(2.0) : 1.0;
    for (int i = 0; i < n; i++) {
      sum += data[i] *
          math.cos((2 * i + 1) * k * math.pi / (2.0 * n));
    }
    result[k] = ck * math.sqrt(2.0 / n) * sum;
  }

  return result;
}

/// Performs 1D IDCT (Inverse DCT)
List<double> idct1D(List<double> dctData) {
  final n = dctData.length;
  final result = List<double>.filled(n, 0.0);

  for (int i = 0; i < n; i++) {
    double sum = 0.0;
    for (int k = 0; k < n; k++) {
      final ck = k == 0 ? 1.0 / math.sqrt(2.0) : 1.0;
      sum += ck * dctData[k] *
          math.cos((2 * i + 1) * k * math.pi / (2.0 * n));
    }
    result[i] = math.sqrt(2.0 / n) * sum;
  }

  return result;
}

