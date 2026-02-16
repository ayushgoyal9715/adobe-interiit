// Service for running Depth Anything V2 ONNX model for depth estimation

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';

import 'base_onnx_service.dart';
import '../isolates/model_isolate.dart';
import '../isolates/isolate_communication.dart';

class DepthService extends BaseOnnxService {
  static final DepthService _instance = DepthService._internal();
  factory DepthService() => _instance;
  DepthService._internal();

  @override
  String get serviceName => 'Depth';

  @override
  Future<void> initialize() async {
    await super.initialize();
    // Models are loaded in isolates, no need to initialize here
    markInitialized();
    print('[Depth] Service initialized (models loaded in isolates)');
  }

  /// Estimates depth map for an image using background isolate.
  /// Returns depth map as List<List<double>> where values are 0-1 (higher = closer).
  Future<List<List<double>>> estimateDepth(
    File imageFile, {
    SendPort? progressPort,
  }) async {
    final totalTimer = Stopwatch()..start();
    print('[Depth] estimateDepth called (using isolate)');

    // Load model bytes in main isolate (before spawning)
    final modelBytes = await rootBundle.load('assets/depth/depth_anything_v2_vits.onnx');

    // Spawn isolate for depth estimation
    final receivePort = ReceivePort();
    final progressReceivePort = progressPort != null ? ReceivePort() : null;

    try {
      await Isolate.spawn(
        modelIsolateEntry,
        IsolateSerializer.createDepthMessage(
          imagePath: imageFile.path,
          modelBytes: modelBytes.buffer.asUint8List(),
          replyPort: receivePort.sendPort,
          progressPort: progressReceivePort?.sendPort,
        ),
      );

      // Listen for progress updates if progress port is provided
      StreamSubscription? progressSubscription;
      if (progressReceivePort != null && progressPort != null) {
        progressSubscription = progressReceivePort.listen((progressData) {
          if (progressData is Map<String, dynamic>) {
            final progressMsg = ProgressMessage.fromJson(progressData);
            IsolateSerializer.sendProgress(
              progressPort,
              progressMsg.stage,
              progressMsg.progress,
              message: progressMsg.message,
            );
          }
        });
      }

      // Wait for result
      final result = await receivePort.first as Map<String, dynamic>;

      await progressSubscription?.cancel();
      progressReceivePort?.close();
      receivePort.close();

      if (result.containsKey('error')) {
        throw Exception(result['error'] as String);
      }

      if (result['success'] == true) {
        final depthMap = result['depthMap'] as List;
        final height = result['height'] as int;

        // Convert nested list to List<List<double>>
        final normalizedDepth = List.generate(
          height,
          (y) => List<double>.from((depthMap[y] as List).cast<double>()),
        );

        totalTimer.stop();
        print(
          '[Depth] TIMER: estimateDepth total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms',
        );
        print('[Depth] Depth estimation complete!');
        return normalizedDepth;
      } else {
        throw Exception('Depth estimation failed: ${result['error']}');
      }
    } catch (e, stackTrace) {
      receivePort.close();
      progressReceivePort?.close();
      print('[Depth] ERROR in estimateDepth: $e');
      print('[Depth] Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Gets average depth value within a masked region.
  /// Returns average depth (0-1 range, higher = closer).
  double getAverageDepthInRegion(
    List<List<double>> depthMap,
    List<List<bool>> mask,
  ) {
    if (depthMap.length != mask.length ||
        (depthMap.isNotEmpty &&
            mask.isNotEmpty &&
            depthMap[0].length != mask[0].length)) {
      throw Exception(
        'Depth map shape doesn\'t match mask shape: '
        'depth=${depthMap.length}x${depthMap.isNotEmpty ? depthMap[0].length : 0}, '
        'mask=${mask.length}x${mask.isNotEmpty ? mask[0].length : 0}',
      );
    }

    double sumDepth = 0.0;
    int count = 0;

    for (int y = 0; y < depthMap.length; y++) {
      for (int x = 0; x < depthMap[y].length; x++) {
        if (y < mask.length && x < mask[y].length && mask[y][x]) {
          sumDepth += depthMap[y][x];
          count++;
        }
      }
    }

    if (count > 0) {
      return sumDepth / count;
    } else {
      // If mask is empty, return middle depth
      return 0.5;
    }
  }

  /// Gets depth value at a specific location, using a small region for robustness.
  /// Returns average depth in the region around (x, y).
  double getDepthAtLocation(
    List<List<double>> depthMap,
    int x,
    int y, {
    int radius = 5,
  }) {
    final height = depthMap.length;
    final width = depthMap.isNotEmpty ? depthMap[0].length : 0;

    // Clamp coordinates
    x = x.clamp(0, width - 1);
    y = y.clamp(0, height - 1);

    // Extract region
    final yMin = (y - radius).clamp(0, height - 1);
    final yMax = (y + radius + 1).clamp(0, height);
    final xMin = (x - radius).clamp(0, width - 1);
    final xMax = (x + radius + 1).clamp(0, width);

    double sumDepth = 0.0;
    int count = 0;

    for (int py = yMin; py < yMax; py++) {
      for (int px = xMin; px < xMax; px++) {
        sumDepth += depthMap[py][px];
        count++;
      }
    }

    return count > 0 ? sumDepth / count : 0.5;
  }

  @override
  void dispose() {
    // Isolates handle their own cleanup
  }
}
