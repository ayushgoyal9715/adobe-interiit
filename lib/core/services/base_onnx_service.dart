// Abstract base class for ONNX services
// Provides common initialization patterns and shared tensor operations
// Reduces duplication across services

import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../utils/onnxruntime_impl.dart' if (dart.library.html) '../utils/onnxruntime_stub.dart';
import '../utils/tensor_utils.dart' as tensor_utils;

abstract class BaseOnnxService {
  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  /// Initialize the service - must be implemented by subclasses
  /// Subclasses should call super.initialize() first
  Future<void> initialize() async {
    if (_isInitialized) {
      print('[${serviceName}] Already initialized, skipping...');
      return;
    }

    try {
      print('[${serviceName}] Starting initialization...');
      OrtEnv.instance.init();
      // Don't set _isInitialized here - let subclasses set it after their initialization
    } catch (e, st) {
      print('[${serviceName}] ERROR during initialization: $e');
      print('[${serviceName}] Stack trace: $st');
      throw Exception('Failed to initialize ${serviceName}: $e');
    }
  }

  /// Mark service as initialized - call this after successful initialization
  void markInitialized() {
    _isInitialized = true;
  }

  /// Service name for logging - must be implemented by subclasses
  String get serviceName;

  /// Load model bytes from assets - must be implemented by subclasses
  Future<ByteData> loadModelBytes(String assetPath) async {
    return await rootBundle.load(assetPath);
  }

  /// Create session options with CPU provider
  OrtSessionOptions createSessionOptions() {
    final sessionOptions = OrtSessionOptions();
    try {
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
      print('[${serviceName}] Using CPU provider');
    } catch (e) {
      print('[${serviceName}] Could not set CPU provider, using default: $e');
    }
    return sessionOptions;
  }

  /// Create ONNX session from buffer
  OrtSession createSessionFromBuffer(
    Uint8List modelBytes,
    OrtSessionOptions? options,
  ) {
    final sessionOptions = options ?? createSessionOptions();
    return OrtSession.fromBuffer(modelBytes, sessionOptions);
  }

  /// Extract tensor data - uses shared utility
  List<double> extractTensorData(OrtValue tensor) {
    return tensor_utils.extractTensorData(tensor);
  }

  /// Flatten list - uses shared utility
  List<double> flattenList(dynamic list) {
    return tensor_utils.flattenList(list);
  }

  /// Dispose resources - must be implemented by subclasses
  void dispose();

  /// Check if service is initialized
  void ensureInitialized() {
    if (!_isInitialized) {
      throw Exception(
        '${serviceName} not initialized. Call initialize() first.',
      );
    }
  }
}
