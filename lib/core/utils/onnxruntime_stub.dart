// Stub implementation for web platform
// ONNX Runtime uses FFI which is not available on web

// This file is used when compiling for web
// The actual implementation is in onnxruntime_impl.dart

// Stub classes to prevent compilation errors on web
class OrtEnv {
  static final OrtEnv instance = OrtEnv._();
  OrtEnv._();
  void init() {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
}

class OrtSessionOptions {
  OrtSessionOptions();
  void appendCPUProvider(dynamic flags) {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
}

class OrtSession {
  OrtSession.fromBuffer(List<int> buffer, OrtSessionOptions options) {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
  OrtSession.fromFile(dynamic file, OrtSessionOptions options) {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
  Future<List<OrtValue?>?> runAsync(OrtRunOptions options, Map<String, OrtValue> inputs) {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
  void release() {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
}

class OrtValue {
  // Stub implementation
  dynamic get value => throw UnsupportedError('ONNX Runtime is not supported on web platform');
}

class OrtValueTensor extends OrtValue {
  OrtValueTensor.createTensorWithDataList(dynamic data, List<int> shape) {
    throw UnsupportedError('ONNX Runtime is not supported on web platform');
  }
}

class OrtRunOptions {
  OrtRunOptions();
}

class CPUFlags {
  static const useArena = 0;
}

