// Service for running MobileSAM ONNX models for image segmentation

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';

import 'base_onnx_service.dart';
import '../isolates/isolate_communication.dart';
import '../../services/model_warmup_service.dart';

class SamService extends BaseOnnxService {
  static final SamService _instance = SamService._internal();
  factory SamService() => _instance;
  SamService._internal();

  // Use isolate from ModelWarmupService (preloaded)
  SendPort? get _isolateSendPort => ModelWarmupService.instance.samIsolateSendPort;
  
  bool _isSessionInitialized = false;
  File? _currentImageFile;
  Completer<void>? _sessionInitCompleter;

  @override
  String get serviceName => 'SAM';

  @override
  Future<void> initialize() async {
    await super.initialize();
    // Models are loaded in isolates, no need to initialize here
    markInitialized();
    // print('[SAM] Service initialized (models loaded in isolates)');
  }

  /// Warm up SAM models by preloading them in the background.
  /// This is now handled by ModelWarmupService at app startup.
  @Deprecated('Use ModelWarmupService.instance.warmUpStartupModels() instead')
  Future<void> warmUp() async {
    // Models are preloaded by ModelWarmupService at startup
    // This method is kept for backward compatibility but does nothing
    print('[SAM] warmUp() is deprecated. Models are preloaded by ModelWarmupService.');
  }

  /// Initialize a SAM session with an image.
  /// Uses preloaded models from ModelWarmupService, runs the encoder,
  /// and caches embeddings for fast subsequent segmentations.
  Future<void> initSession(File imageFile, {SendPort? progressPort}) async {
    final imagePath = imageFile.path;

    // If a session for this image is already ready, reuse it
    if (_isSessionInitialized && _currentImageFile?.path == imagePath) {
      return;
    }

    // If a session initialization is in flight, wait for it to finish
    if (_sessionInitCompleter != null) {
      await _sessionInitCompleter!.future;
      // After pending init completes, re-check session state
      if (_isSessionInitialized && _currentImageFile?.path == imagePath) {
        return;
      }
    }

    // Dispose existing session if different image
    if (_isSessionInitialized && _currentImageFile?.path != imagePath) {
      dispose();
    }

    // Prevent concurrent initialization for same/different images
    final initCompleter = Completer<void>();
    _sessionInitCompleter = initCompleter;

    try {
      final totalTimer = Stopwatch()..start();
      // If same image, no need to reinitialize (may have finished while awaiting)
      if (_isSessionInitialized && _currentImageFile?.path == imagePath) {
        initCompleter.complete();
        return;
      }

      // Ensure models are preloaded
      if (_isolateSendPort == null) {
        throw Exception('SAM models not preloaded. Ensure ModelWarmupService.instance.warmUpStartupModels() was called at app startup.');
      }

      // Setup progress forwarding if needed
      final progressReceivePort = progressPort != null ? ReceivePort() : null;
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

      // Create receive port for response
      final receivePort = ReceivePort();
      final completer = Completer<Map<String, dynamic>>();

      // Listen for response
      receivePort.listen((result) {
        if (result is Map<String, dynamic>) {
          completer.complete(result);
        }
      });

      // Send init message (models are already preloaded, no need to pass bytes)
      _isolateSendPort!.send(IsolateSerializer.createSAMInitMessage(
        imagePath: imageFile.path,
        replyPort: receivePort.sendPort,
        progressPort: progressReceivePort?.sendPort,
      ));

      // Wait for result
      final waitResultTimer = Stopwatch()..start();
      final result = await completer.future;
      waitResultTimer.stop();
      print('[SAM] TIMER: initSession_wait_for_result took ${waitResultTimer.elapsedMilliseconds}.${(waitResultTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
      
      await progressSubscription?.cancel();
      progressReceivePort?.close();
      receivePort.close();

      if (result.containsKey('error')) {
        throw Exception(result['error'] as String);
      }

      if (result['success'] == true) {
        _isSessionInitialized = true;
        _currentImageFile = imageFile;
        totalTimer.stop();
        print('[SAM] TIMER: initSession total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
        initCompleter.complete();
      } else {
        final error = Exception('SAM session initialization failed: ${result['error']}');
        initCompleter.completeError(error);
        throw error;
      }
    } catch (e) {
      if (!initCompleter.isCompleted) {
        initCompleter.completeError(e);
      }
      rethrow;
    } finally {
      if (identical(_sessionInitCompleter, initCompleter)) {
        _sessionInitCompleter = null;
      }
    }
  }

  /// Segment using cached embeddings.
  /// Returns raw mask bytes (256x256) as Uint8List.
  Future<Map<String, dynamic>> segment(
    double x,
    double y,
    double imageWidth,
    double imageHeight, {
    SendPort? progressPort,
  }) async {
    final totalTimer = Stopwatch()..start();
    
    if (!_isSessionInitialized || _isolateSendPort == null) {
      throw Exception('SAM session not initialized. Call initSession() first.');
    }

    // Setup progress forwarding if needed
    final progressReceivePort = progressPort != null ? ReceivePort() : null;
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

    // Create receive port for response
    final receivePort = ReceivePort();
    final completer = Completer<Map<String, dynamic>>();

    // Listen for response
    receivePort.listen((result) {
      if (result is Map<String, dynamic>) {
        completer.complete(result);
      }
    });

    // Send segment message
    _isolateSendPort!.send(IsolateSerializer.createSAMSegmentMessage(
      x: x,
      y: y,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
      replyPort: receivePort.sendPort,
      progressPort: progressReceivePort?.sendPort,
    ));

    // Wait for result
    final waitResultTimer = Stopwatch()..start();
    final result = await completer.future;
    waitResultTimer.stop();
    print('[SAM] TIMER: segment_wait_for_result took ${waitResultTimer.elapsedMilliseconds}.${(waitResultTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
    
    await progressSubscription?.cancel();
    progressReceivePort?.close();
    receivePort.close();

    if (result.containsKey('error')) {
      throw Exception(result['error'] as String);
    }

    if (result['success'] == true) {
      totalTimer.stop();
      print('[SAM] TIMER: segment total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
      return {
        'mask': result['mask'] as Uint8List,
        'maskWidth': result['maskWidth'] as int,
        'maskHeight': result['maskHeight'] as int,
        'originalWidth': result['originalWidth'] as int,
        'originalHeight': result['originalHeight'] as int,
      };
    } else {
      throw Exception('SAM segmentation failed: ${result['error']}');
    }
  }

  // ---- Helpers ----

  @override
  void dispose() {
    // Don't kill the isolate - it's managed by ModelWarmupService
    // Just reset session state
    _isSessionInitialized = false;
    _currentImageFile = null;
  }

  /// Legacy method - kept for backward compatibility.
  /// Use initSession() + segment() for better performance.
  @Deprecated('Do not use')
  Future<List<List<bool>>> segmentFromPoint(
    File imageFile,
    double x,
    double y,
    double imageWidth,
    double imageHeight, {
    SendPort? progressPort,
  }) async {
    throw UnimplementedError('Use initSession() + segment() instead');
  }
}
