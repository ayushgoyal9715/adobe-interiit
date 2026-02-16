// Isolate communication utilities for serialization and message passing
// Handles data serialization between main isolate and background isolates

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// Message types for isolate communication
enum IsolateMessageType {
  depthEstimation,
  samSegmentation,
  colorization,
  imageProcessing,
  progress,
  error,
  result,
}

/// Base message structure for isolate communication
class IsolateMessage {
  final IsolateMessageType type;
  final Map<String, dynamic> data;
  final SendPort? replyPort;

  IsolateMessage({
    required this.type,
    required this.data,
    this.replyPort,
  });
}

/// Progress update message
class ProgressMessage {
  final String stage;
  final double progress; // 0.0 to 1.0
  final String? message;

  ProgressMessage({
    required this.stage,
    required this.progress,
    this.message,
  });

  Map<String, dynamic> toJson() => {
        'stage': stage,
        'progress': progress,
        'message': message,
      };

  factory ProgressMessage.fromJson(Map<String, dynamic> json) => ProgressMessage(
        stage: json['stage'] as String,
        progress: json['progress'] as double,
        message: json['message'] as String?,
      );
}

/// Serialization utilities for isolate communication
class IsolateSerializer {
  /// Serialize image to bytes for isolate communication
  static Future<Uint8List> serializeImage(img.Image image) async {
    return Uint8List.fromList(img.encodePng(image));
  }

  /// Deserialize image from bytes
  static img.Image? deserializeImage(Uint8List bytes) {
    return img.decodeImage(bytes);
  }

  /// Serialize file path (just pass the path string)
  static String serializeFilePath(File file) {
    return file.path;
  }

  /// Create a message map for depth estimation
  static Map<String, dynamic> createDepthMessage({
    required String imagePath,
    required Uint8List modelBytes,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'depth',
      'imagePath': imagePath,
      'modelBytes': modelBytes,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for SAM segmentation (legacy - kept for backward compatibility)
  static Map<String, dynamic> createSAMMessage({
    required String imagePath,
    required Uint8List encoderBytes,
    required Uint8List decoderBytes,
    required double x,
    required double y,
    required double imageWidth,
    required double imageHeight,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'sam',
      'imagePath': imagePath,
      'encoderBytes': encoderBytes,
      'decoderBytes': decoderBytes,
      'x': x,
      'y': y,
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for SAM model preloading (hot standby)
  /// Uses new naming convention: preload_sam
  static Map<String, dynamic> createPreloadSAMMessage({
    required Uint8List encoderBytes,
    required Uint8List decoderBytes,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'preload_sam',
      'encoderBytes': encoderBytes,
      'decoderBytes': decoderBytes,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for SAM model preloading (hot standby)
  /// Legacy method - kept for backward compatibility
  @Deprecated('Use createPreloadSAMMessage instead')
  static Map<String, dynamic> createSAMPreloadMessage({
    required Uint8List encoderBytes,
    required Uint8List decoderBytes,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'sam_preload',
      'encoderBytes': encoderBytes,
      'decoderBytes': decoderBytes,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for Depth model preloading (using file for memory mapping)
  static Map<String, dynamic> createPreloadDepthMessage({
    required String modelPath,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'preload_depth',
      'modelPath': modelPath,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for SAM session initialization
  static Map<String, dynamic> createSAMInitMessage({
    required String imagePath,
    Uint8List? encoderBytes,
    Uint8List? decoderBytes,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'sam_init',
      'imagePath': imagePath,
      if (encoderBytes != null) 'encoderBytes': encoderBytes,
      if (decoderBytes != null) 'decoderBytes': decoderBytes,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for SAM segmentation (using cached embeddings)
  static Map<String, dynamic> createSAMSegmentMessage({
    required double x,
    required double y,
    required double imageWidth,
    required double imageHeight,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'sam_segment',
      'x': x,
      'y': y,
      'imageWidth': imageWidth,
      'imageHeight': imageHeight,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for colorization
  static Map<String, dynamic> createColorizationMessage({
    required String imagePath,
    List<List<bool>>? mask,
    required Uint8List modelBytes,
    required Uint8List dataBytes,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'colorization',
      'imagePath': imagePath,
      'mask': mask,
      'modelBytes': modelBytes,
      'dataBytes': dataBytes,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Create a message map for image processing
  static Map<String, dynamic> createProcessingMessage({
    required String imagePath,
    required Map<String, dynamic> processingParams,
    required SendPort replyPort,
    SendPort? progressPort,
  }) {
    return {
      'type': 'processing',
      'imagePath': imagePath,
      'params': processingParams,
      'replyPort': replyPort,
      'progressPort': progressPort,
    };
  }

  /// Send progress update through progress port
  static void sendProgress(
    SendPort? progressPort,
    String stage,
    double progress, {
    String? message,
  }) {
    if (progressPort != null) {
      try {
        progressPort.send(ProgressMessage(
          stage: stage,
          progress: progress,
          message: message,
        ).toJson());
      } catch (e) {
        // Progress port might be closed, ignore
        print('[IsolateSerializer] Error sending progress: $e');
      }
    }
  }

  /// Send result through reply port
  static void sendResult(SendPort replyPort, Map<String, dynamic> result) {
    try {
      replyPort.send(result);
    } catch (e) {
      print('[IsolateSerializer] Error sending result: $e');
      rethrow;
    }
  }

  /// Send error through reply port
  static void sendError(SendPort replyPort, String error, [StackTrace? stackTrace]) {
    try {
      replyPort.send({
        'error': error,
        'stackTrace': stackTrace?.toString(),
      });
    } catch (e) {
      print('[IsolateSerializer] Error sending error: $e');
      rethrow;
    }
  }
}

/// Hash function for cache keys
String hashParams(Map<String, dynamic> params) {
  final buffer = StringBuffer();
  params.forEach((key, value) {
    buffer.write('$key:');
    if (value is List) {
      buffer.write(value.join(','));
    } else if (value is Map) {
      buffer.write(hashParams(value as Map<String, dynamic>));
    } else {
      buffer.write(value.toString());
    }
    buffer.write(';');
  });
  return buffer.toString().hashCode.toString();
}

