# Background Isolate Implementation

## Overview

This document describes the background isolate implementation for running ONNX model inference and heavy image processing operations without blocking the UI thread.

## Problem Statement

Previously, all model inference (depth estimation, SAM segmentation, colorization) and heavy image processing operations ran on the main UI thread, causing:
- UI freezing during model inference
- Poor user experience with unresponsive interfaces
- Inability to show progress updates during processing
- Performance bottlenecks on single-threaded operations

## Solution Architecture

### Core Components

1. **Isolate Infrastructure** (`lib/core/isolates/`)
   - `model_isolate.dart` - Handles ONNX model operations (depth, SAM, colorization)
   - `processing_isolate.dart` - Handles heavy image processing operations
   - `isolate_communication.dart` - Message passing and serialization utilities

2. **Service Layer** (`lib/core/services/`)
   - `depth_service.dart` - Depth estimation using isolates
   - `sam_service.dart` - SAM segmentation using isolates
   - `colorization_service.dart` - Colorization using isolates (placeholder)

3. **Progress Tracking** (`lib/core/utils/`, `lib/core/widgets/`)
   - `progress_tracker.dart` - Multi-step progress state management
   - `progressive_loader.dart` - Progressive loading UI components
   - `loading_overlay.dart` - Enhanced loading overlay with progress support

4. **Caching System** (`lib/core/cache/`)
   - `model_cache.dart` - Cache for model outputs (depth maps, masks, colorization)
   - `processing_cache.dart` - Cache for processed images

## How It Works

### Model Inference Flow

```
Main Thread                    Background Isolate
     |                                |
     |-- Load model bytes ----------->|
     |-- Spawn isolate --------------->|
     |                                |-- Initialize ONNX
     |                                |-- Load image
     |                                |-- Preprocess
     |<-- Progress updates -----------|-- Run inference
     |                                |-- Postprocess
     |<-- Result ---------------------|-- Return result
     |                                |
```

### Key Implementation Details

#### 1. Model Loading

**Important**: Isolates cannot access Flutter's `ServicesBinding`, so model assets must be loaded in the main isolate before spawning:

```dart
// In service (main isolate)
final modelBytes = await rootBundle.load('assets/depth/depth_anything_v2_vits.onnx');

// Pass bytes to isolate
await Isolate.spawn(
  modelIsolateEntry,
  IsolateSerializer.createDepthMessage(
    imagePath: imageFile.path,
    modelBytes: modelBytes.buffer.asUint8List(), // Pass bytes
    replyPort: receivePort.sendPort,
  ),
);
```

#### 2. Message Passing

Messages are passed between isolates using `SendPort` and `ReceivePort`:

```dart
// Main isolate
final receivePort = ReceivePort();
final progressReceivePort = ReceivePort();

await Isolate.spawn(
  modelIsolateEntry,
  {
    'type': 'sam',
    'imagePath': imageFile.path,
    'encoderBytes': encoderBytes,
    'decoderBytes': decoderBytes,
    'replyPort': receivePort.sendPort,
    'progressPort': progressReceivePort.sendPort,
  },
);

// Listen for results
final result = await receivePort.first;
```

#### 3. Progress Updates

Progress is reported from the isolate back to the main thread:

```dart
// In isolate
IsolateSerializer.sendProgress(
  progressPort,
  'inference',
  0.5,
  message: 'Running inference...',
);

// In main isolate
progressReceivePort.listen((progressData) {
  final progressMsg = ProgressMessage.fromJson(progressData);
  // Update UI with progress
});
```

## File Structure

```
lib/core/
├── isolates/
│   ├── model_isolate.dart          # ONNX model operations in isolate
│   ├── processing_isolate.dart     # Image processing in isolate
│   └── isolate_communication.dart  # Message passing utilities
├── services/
│   ├── depth_service.dart          # Depth estimation service
│   ├── sam_service.dart            # SAM segmentation service
│   └── colorization_service.dart   # Colorization service
├── cache/
│   ├── model_cache.dart            # Model output caching
│   └── processing_cache.dart       # Processed image caching
├── utils/
│   └── progress_tracker.dart       # Progress state management
└── widgets/
    ├── progressive_loader.dart     # Progressive loading UI
    └── loading_overlay.dart        # Enhanced loading overlay
```

## Usage Examples

### Depth Estimation with Progress

```dart
// Setup progress tracking
final tracker = ProgressTracker(stages: ProgressStages.depthEstimation);
tracker.start();

// Create progress port
final progressPort = ReceivePort();
progressPort.listen((data) {
  if (data is Map<String, dynamic>) {
    final msg = ProgressMessage.fromJson(data);
    tracker.updateStage(msg.stage, msg.progress, message: msg.message);
  }
});

// Run depth estimation
final depthService = DepthService();
final depthMap = await depthService.estimateDepth(
  imageFile,
  progressPort: progressPort.sendPort,
);
```

### SAM Segmentation

```dart
final samService = SamService();
final mask = await samService.segmentFromPoint(
  imageFile,
  x,
  y,
  imageWidth,
  imageHeight,
  progressPort: progressPort?.sendPort,
);
```

### Using Progressive Loader in UI

```dart
LoadingOverlay(
  isVisible: _isProcessing,
  tracker: _progressTracker, // Shows multi-step progress
)
```

## Benefits

1. **Non-blocking UI**: All heavy operations run in background isolates
2. **Responsive Interface**: UI remains interactive during processing
3. **Progress Feedback**: Real-time progress updates with multi-step indicators
4. **Better Performance**: Parallel processing capabilities
5. **Scalability**: Easy to add new model operations

## Caching Strategy

### Model Output Caching

- **Depth Maps**: Cached by image path
- **SAM Masks**: Cached by (image path, x, y, width, height)
- **Colorization**: Cached by (image path, mask hash)

### Cache Keys

```dart
// Depth map
final key = depthMapCacheKey(imagePath);

// SAM mask
final key = samMaskCacheKey(imagePath, x, y, width, height);

// Processed image
final key = processedImageCacheKey(imagePath, params);
```

## Performance Considerations

1. **Model Loading**: Models are loaded once per isolate spawn (not cached between spawns)
2. **Memory Management**: Isolates are cleaned up after operations complete
3. **Cache Limits**: LRU eviction with configurable size limits (default 200MB for models, 300MB for processed images)
4. **Progress Updates**: Throttled to prevent excessive UI updates

## Limitations

1. **Model Loading**: Models must be loaded in main isolate before passing to isolate
2. **Serialization**: Only serializable data can be passed between isolates
3. **Memory**: Each isolate has its own memory space (models loaded per isolate)
4. **Initialization**: ONNX environment initialized per isolate

## Future Improvements

1. **Isolate Pooling**: Reuse isolates to avoid repeated model loading
2. **Model Caching in Isolates**: Cache loaded models within isolate lifecycle
3. **Batch Processing**: Process multiple images in parallel
4. **GPU Support**: When ONNX Runtime Flutter supports GPU, leverage in isolates

## Troubleshooting

### Common Issues

1. **"Binding has not yet been initialized"**
   - **Cause**: Trying to use `rootBundle` in isolate
   - **Solution**: Load assets in main isolate, pass bytes to isolate

2. **Memory Issues**
   - **Cause**: Too many isolates or large cache
   - **Solution**: Adjust cache limits, ensure isolates are cleaned up

3. **Progress Not Updating**
   - **Cause**: Progress port not properly connected
   - **Solution**: Ensure `progressPort` is passed and listener is set up

## Related Documentation

- [Caching Strategy](./caching.md) - Detailed caching implementation
- [Progress Tracking](./progress.md) - Progress tracking system
- [Performance Optimization](./performance.md) - Overall performance optimizations

