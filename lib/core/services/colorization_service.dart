// Service for running B&W to Color ONNX model for image colorization

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'base_onnx_service.dart';
import '../isolates/model_isolate.dart';
import '../isolates/isolate_communication.dart';

class ColorizationService extends BaseOnnxService {
  static final ColorizationService _instance = ColorizationService._internal();
  factory ColorizationService() => _instance;
  ColorizationService._internal();

  @override
  String get serviceName => 'Colorization';

  @override
  Future<void> initialize() async {
    await super.initialize();
    // Models are loaded in isolates, no need to initialize here
    markInitialized();
    print('[Colorization] Service initialized (models loaded in isolates)');
  }

  /// Colorize a black and white image using background isolate.
  /// If mask is provided, only colorize the masked area and blend with original.
  /// Returns the colorized image as img.Image.
  Future<img.Image> colorize(File imageFile, {List<List<bool>>? mask, SendPort? progressPort}) async {
    final totalTimer = Stopwatch()..start();
    print('[Colorization] colorize called (using isolate)');

    if (!isInitialized) {
      await initialize();
    }

    // Load model bytes in main isolate (before spawning)
    final modelBytes = await rootBundle.load('assets/ddcolor/model.onnx');
    final dataBytes = await rootBundle.load('assets/ddcolor/model.data');

    // Spawn isolate for colorization
    final receivePort = ReceivePort();
    final progressReceivePort = progressPort != null ? ReceivePort() : null;

    try {
      await Isolate.spawn(
        modelIsolateEntry,
        IsolateSerializer.createColorizationMessage(
          imagePath: imageFile.path,
          mask: mask,
          modelBytes: modelBytes.buffer.asUint8List(),
          dataBytes: dataBytes.buffer.asUint8List(),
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
        final imageBytes = result['imageBytes'] as Uint8List;
        final decodedImage = img.decodeImage(imageBytes);
        
        if (decodedImage == null) {
          throw Exception('Failed to decode colorized image');
        }

        totalTimer.stop();
        print('[Colorization] TIMER: colorize total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
        print('[Colorization] Colorization complete!');
        return decodedImage;
      } else {
        throw Exception('Colorization failed: ${result['error']}');
      }
    } catch (e, stackTrace) {
      receivePort.close();
      progressReceivePort?.close();
      print('[Colorization] ERROR in colorize: $e');
      print('[Colorization] Stack trace: $stackTrace');
      rethrow;
    }
  }

  @override
  void dispose() {
    // Isolates handle their own cleanup
  }
}
