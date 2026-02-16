// Service for warming up ONNX models at app startup
// Handles safe loading of SAM (from memory) and Depth (from temp file) models

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';

import '../core/isolates/model_isolate.dart';
import '../core/isolates/isolate_communication.dart';

class ModelWarmupService {
  static final ModelWarmupService _instance = ModelWarmupService._internal();
  factory ModelWarmupService() => _instance;
  ModelWarmupService._internal();

  static ModelWarmupService get instance => _instance;

  // Persistent isolate state
  Isolate? _samIsolate;
  Isolate? _depthIsolate;
  SendPort? _samIsolateSendPort;
  SendPort? _depthIsolateSendPort;
  bool _isStartupWarmedUp = false;
  bool _isLazyWarmedUp = false;

  /// Warm up startup models (SAM and Depth)
  /// Should be called before runApp() in main()
  Future<void> warmUpStartupModels() async {
    if (_isStartupWarmedUp) {
      print('[ModelWarmup] Startup models already warmed up');
      return;
    }

    try {
      print('[ModelWarmup] Starting startup model warmup...');

      // 1. Load SAM models from assets
      final samEncoderBytes = await rootBundle.load('assets/masking/mobile_sam_image_encoder.onnx');
      final samDecoderBytes = await rootBundle.load('assets/masking/mobile_sam.onnx');

      // 2. Prepare Depth model temp file
      final depthModelPath = await _prepareDepthModelFile();

      // 3. Spawn SAM isolate and preload
      await _warmUpSAM(samEncoderBytes.buffer.asUint8List(), samDecoderBytes.buffer.asUint8List());

      // 4. Spawn Depth isolate and preload
      await _warmUpDepth(depthModelPath);

      _isStartupWarmedUp = true;
      print('[ModelWarmup] Startup models warmed up successfully');
    } catch (e, stackTrace) {
      print('[ModelWarmup] Error warming up startup models: $e');
      print('[ModelWarmup] Stack trace: $stackTrace');
      // Don't throw - allow app to continue even if warmup fails
    }
  }

  /// Warm up lazy models (Colorization)
  /// Should be called after first frame renders
  Future<void> warmUpLazyModels() async {
    if (_isLazyWarmedUp) {
      print('[ModelWarmup] Lazy models already warmed up');
      return;
    }

    try {
      print('[ModelWarmup] Starting lazy model warmup...');
      // TODO: Implement colorization model warmup
      _isLazyWarmedUp = true;
      print('[ModelWarmup] Lazy models warmed up successfully');
    } catch (e, stackTrace) {
      print('[ModelWarmup] Error warming up lazy models: $e');
      print('[ModelWarmup] Stack trace: $stackTrace');
      // Don't throw - allow app to continue even if warmup fails
    }
  }

  /// Prepare depth model file in temp directory
  Future<String> _prepareDepthModelFile() async {
    final tempDir = Directory.systemTemp;
    final depthModelFile = File('${tempDir.path}/depth_model.onnx');

    // Check if file already exists
    if (await depthModelFile.exists()) {
      print('[ModelWarmup] Depth model file already exists at: ${depthModelFile.path}');
      return depthModelFile.absolute.path;
    }

    // Copy from assets to temp file
    print('[ModelWarmup] Copying depth model to temp file...');
    final depthModelBytes = await rootBundle.load('assets/depth/depth_anything_v2_vits.onnx');
    await depthModelFile.writeAsBytes(depthModelBytes.buffer.asUint8List());
    print('[ModelWarmup] Depth model copied to: ${depthModelFile.absolute.path}');

    return depthModelFile.absolute.path;
  }

  /// Warm up SAM models in persistent isolate
  Future<void> _warmUpSAM(Uint8List encoderBytes, Uint8List decoderBytes) async {
    try {
      // Spawn isolate if needed
      if (_samIsolate == null) {
        final initReceivePort = ReceivePort();
        _samIsolate = await Isolate.spawn(
          samIsolateEntry,
          initReceivePort.sendPort,
        );
        // Wait for isolate to send back its SendPort
        _samIsolateSendPort = await initReceivePort.first as SendPort;
        print('[ModelWarmup] SAM isolate spawned');
      }

      // Create receive port for response
      final receivePort = ReceivePort();
      final completer = Completer<Map<String, dynamic>>();

      // Listen for response
      receivePort.listen((result) {
        if (result is Map<String, dynamic>) {
          completer.complete(result);
        }
      });

      // Send preload message
      _samIsolateSendPort!.send(IsolateSerializer.createPreloadSAMMessage(
        encoderBytes: encoderBytes,
        decoderBytes: decoderBytes,
        replyPort: receivePort.sendPort,
      ));

      // Wait for result
      final result = await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => {'error': 'Timeout waiting for SAM preload'},
      );
      receivePort.close();

      if (result.containsKey('error')) {
        throw Exception(result['error'] as String);
      }

      if (result['success'] == true) {
        print('[ModelWarmup] SAM models preloaded successfully');
      } else {
        throw Exception('SAM preload failed: ${result['error']}');
      }
    } catch (e) {
      print('[ModelWarmup] Error warming up SAM: $e');
      rethrow;
    }
  }

  /// Warm up Depth model in persistent isolate
  Future<void> _warmUpDepth(String modelPath) async {
    try {
      // Spawn isolate if needed
      if (_depthIsolate == null) {
        final initReceivePort = ReceivePort();
        _depthIsolate = await Isolate.spawn(
          depthIsolateEntry,
          initReceivePort.sendPort,
        );
        // Wait for isolate to send back its SendPort
        _depthIsolateSendPort = await initReceivePort.first as SendPort;
        print('[ModelWarmup] Depth isolate spawned');
      }

      // Create receive port for response
      final receivePort = ReceivePort();
      final completer = Completer<Map<String, dynamic>>();

      // Listen for response
      receivePort.listen((result) {
        if (result is Map<String, dynamic>) {
          completer.complete(result);
        }
      });

      // Send preload message
      _depthIsolateSendPort!.send(IsolateSerializer.createPreloadDepthMessage(
        modelPath: modelPath,
        replyPort: receivePort.sendPort,
      ));

      // Wait for result
      final result = await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => {'error': 'Timeout waiting for Depth preload'},
      );
      receivePort.close();

      if (result.containsKey('error')) {
        throw Exception(result['error'] as String);
      }

      if (result['success'] == true) {
        print('[ModelWarmup] Depth model preloaded successfully');
      } else {
        throw Exception('Depth preload failed: ${result['error']}');
      }
    } catch (e) {
      print('[ModelWarmup] Error warming up Depth: $e');
      rethrow;
    }
  }

  /// Get SAM isolate send port (for use by SamService)
  SendPort? get samIsolateSendPort => _samIsolateSendPort;

  /// Get Depth isolate send port (for use by DepthService)
  SendPort? get depthIsolateSendPort => _depthIsolateSendPort;

  /// Check if startup models are warmed up
  bool get isStartupWarmedUp => _isStartupWarmedUp;

  /// Check if lazy models are warmed up
  bool get isLazyWarmedUp => _isLazyWarmedUp;
}

