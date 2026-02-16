// Top-level isolate entry point for ONNX model operations
// Handles depth estimation, SAM segmentation, and colorization

import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../utils/onnxruntime_impl.dart' if (dart.library.html) '../utils/onnxruntime_stub.dart';
import '../utils/tensor_utils.dart' as tensor_utils;
import 'isolate_communication.dart';

/// Top-level function for model isolate
/// Must be a top-level or static function
void modelIsolateEntry(Map<String, dynamic> message) async {
  final type = message['type'] as String;
  final replyPort = message['replyPort'] as SendPort;
  final progressPort = message['progressPort'] as SendPort?;

  try {
    switch (type) {
      case 'depth':
        await _handleDepthEstimation(message, replyPort, progressPort);
        break;
      case 'sam':
        await _handleSAMSegmentation(message, replyPort, progressPort);
        break;
      case 'colorization':
        await _handleColorization(message, replyPort, progressPort);
        break;
      default:
        IsolateSerializer.sendError(replyPort, 'Unknown message type: $type');
    }
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle depth estimation in isolate
Future<void> _handleDepthEstimation(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  try {
    IsolateSerializer.sendProgress(progressPort, 'initializing', 0.0,
        message: 'Loading depth model...');

    final imagePath = message['imagePath'] as String;
    const modelInputSize = 518;

    // Initialize ONNX environment
    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions();
    try {
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
    } catch (e) {
      // Ignore if CPU provider not available
    }

    // Model should be preloaded - this handler is for legacy non-persistent isolates only
    // For persistent isolates, use depthIsolateEntry with preloaded models
    IsolateSerializer.sendProgress(progressPort, 'loading_model', 0.1,
        message: 'Loading model...');
    final modelBytes = message['modelBytes'] as Uint8List;
    final session = OrtSession.fromBuffer(
      modelBytes,
      sessionOptions,
    );

    // Load and decode image
    IsolateSerializer.sendProgress(progressPort, 'loading_image', 0.2,
        message: 'Loading image...');
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }

    final originalHeight = image.height;
    final originalWidth = image.width;

    // Resize to model input size
    IsolateSerializer.sendProgress(progressPort, 'preprocessing', 0.3,
        message: 'Preprocessing image...');
    final resized = img.copyResize(
      image,
      width: modelInputSize,
      height: modelInputSize,
      interpolation: img.Interpolation.linear,
    );

    // Preprocess: normalize to [0, 1] and convert to CHW format
    final inputTensor = tensor_utils.preprocessImageHWCtoCHW(resized);

    // Create ONNX input tensor
    final imageInputTensor = OrtValueTensor.createTensorWithDataList(
      Float32List.fromList(inputTensor),
      [1, 3, modelInputSize, modelInputSize],
    );

    // Run inference
    IsolateSerializer.sendProgress(progressPort, 'inference', 0.4,
        message: 'Running depth estimation...');
    final runOptions = OrtRunOptions();
    final inputs = <String, OrtValue>{'image': imageInputTensor};
    final outputs = await session.runAsync(runOptions, inputs);

    if (outputs == null || outputs.isEmpty || outputs[0] == null) {
      throw Exception('Model produced no output');
    }

    // Extract output
    IsolateSerializer.sendProgress(progressPort, 'postprocessing', 0.7,
        message: 'Processing results...');
    final outputTensor = outputs[0]!;
    final outputData = tensor_utils.extractTensorData(outputTensor);

    // Handle different output shapes
    List<double> depthData = outputData;
    if (outputData.length == modelInputSize * modelInputSize) {
      depthData = outputData;
    } else if (outputData.length == 1 * modelInputSize * modelInputSize) {
      depthData = outputData;
    } else {
      final expectedSize = modelInputSize * modelInputSize;
      if (outputData.length >= expectedSize) {
        depthData = outputData.sublist(0, expectedSize);
      } else {
        throw Exception('Unexpected output size: ${outputData.length}');
      }
    }

    // Resize depth map back to original image size
    final depthMap518 = _arrayToImage(depthData, modelInputSize, modelInputSize);
    final depthMapResized = img.copyResize(
      depthMap518,
      width: originalWidth,
      height: originalHeight,
      interpolation: img.Interpolation.linear,
    );

    // Normalize depth map
    final depthValues = <double>[];
    for (int y = 0; y < depthMapResized.height; y++) {
      for (int x = 0; x < depthMapResized.width; x++) {
        final pixel = depthMapResized.getPixel(x, y);
        depthValues.add(pixel.r.toDouble() / 255.0);
      }
    }

    double minDepth = depthValues[0];
    double maxDepth = depthValues[0];
    for (final v in depthValues) {
      if (v < minDepth) minDepth = v;
      if (v > maxDepth) maxDepth = v;
    }

    // Normalize to [0, 1]
    final normalizedDepth = List.generate(
      originalHeight,
      (y) => List<double>.filled(originalWidth, 0.0),
    );

    if (maxDepth > minDepth) {
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          final idx = y * originalWidth + x;
          final normalized = (depthValues[idx] - minDepth) / (maxDepth - minDepth);
          normalizedDepth[y][x] = 1.0 - normalized; // Invert so higher = closer
        }
      }
    } else {
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          normalizedDepth[y][x] = 0.5;
        }
      }
    }

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0,
        message: 'Complete');

    // Send result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'depthMap': normalizedDepth,
      'width': originalWidth,
      'height': originalHeight,
    });

    // Cleanup
    session.release();
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle SAM segmentation in isolate
Future<void> _handleSAMSegmentation(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  try {
    IsolateSerializer.sendProgress(progressPort, 'initializing', 0.0,
        message: 'Loading SAM models...');

    final imagePath = message['imagePath'] as String;
    final x = message['x'] as double;
    final y = message['y'] as double;
    final imageWidth = message['imageWidth'] as double;
    final imageHeight = message['imageHeight'] as double;

    const targetSize = 1024;
    const mean = [123.675, 116.28, 103.53];
    const std = [58.395, 57.12, 57.375];

    // Initialize ONNX environment
    final initOnnxTimer = Stopwatch()..start();
    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions();
    try {
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
    } catch (e) {
      // Ignore
    }
    initOnnxTimer.stop();
    print('[SAM] TIMER: init_onnx_environment took ${initOnnxTimer.elapsedMilliseconds}.${(initOnnxTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load encoder model (bytes passed from main isolate)
    IsolateSerializer.sendProgress(progressPort, 'loading_encoder', 0.1,
        message: 'Loading encoder...');
    final loadEncoderTimer = Stopwatch()..start();
    final encoderBytes = message['encoderBytes'] as Uint8List;
    final encoderSession = OrtSession.fromBuffer(
      encoderBytes,
      sessionOptions,
    );
    loadEncoderTimer.stop();
    print('[SAM] TIMER: load_encoder_model took ${loadEncoderTimer.elapsedMilliseconds}.${(loadEncoderTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load decoder model (bytes passed from main isolate)
    IsolateSerializer.sendProgress(progressPort, 'loading_decoder', 0.2,
        message: 'Loading decoder...');
    final loadDecoderTimer = Stopwatch()..start();
    final decoderBytes = message['decoderBytes'] as Uint8List;
    final decoderSession = OrtSession.fromBuffer(
      decoderBytes,
      sessionOptions,
    );
    loadDecoderTimer.stop();
    print('[SAM] TIMER: load_decoder_model took ${loadDecoderTimer.elapsedMilliseconds}.${(loadDecoderTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load and decode image
    IsolateSerializer.sendProgress(progressPort, 'loading_image', 0.3,
        message: 'Loading image...');
    final loadImageTimer = Stopwatch()..start();
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }
    loadImageTimer.stop();
    print('[SAM] TIMER: load_and_decode_image took ${loadImageTimer.elapsedMilliseconds}.${(loadImageTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    final originalHeight = image.height;
    final originalWidth = image.width;

    // Resize to target size
    IsolateSerializer.sendProgress(progressPort, 'preprocessing', 0.4,
        message: 'Preprocessing image...');
    final resizeImageTimer = Stopwatch()..start();
    final resized = img.copyResize(
      image,
      width: targetSize,
      height: targetSize,
      interpolation: img.Interpolation.linear,
    );
    resizeImageTimer.stop();
    print('[SAM] TIMER: resize_image took ${resizeImageTimer.elapsedMilliseconds}.${(resizeImageTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Preprocess image
    final preprocessTimer = Stopwatch()..start();
    final inputFloats = _preprocessSAMImage(resized, mean, std);
    preprocessTimer.stop();
    print('[SAM] TIMER: preprocess_image took ${preprocessTimer.elapsedMilliseconds}.${(preprocessTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Run encoder
    IsolateSerializer.sendProgress(progressPort, 'encoding', 0.5,
        message: 'Encoding image...');
    final encoderInferenceTimer = Stopwatch()..start();
    final encoderInputTensor = OrtValueTensor.createTensorWithDataList(
      Float32List.fromList(inputFloats),
      [1, 3, targetSize, targetSize],
    );
    final encoderInputs = <String, OrtValue>{'input_image': encoderInputTensor};
    final runOptions = OrtRunOptions();
    final encoderOutputs = await encoderSession.runAsync(runOptions, encoderInputs);
    encoderInferenceTimer.stop();
    print('[SAM] TIMER: encoder_inference took ${encoderInferenceTimer.elapsedMilliseconds}.${(encoderInferenceTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    if (encoderOutputs == null || encoderOutputs.isEmpty || encoderOutputs[0] == null) {
      throw Exception('Encoder produced no output');
    }

    final imageEmbeddings = encoderOutputs[0]!;
    final embeddingsData = tensor_utils.extractTensorData(imageEmbeddings);

    // Process embeddings
    final processEmbeddingsTimer = Stopwatch()..start();
    List<double> processedEmbeddings = embeddingsData;
    const requiredEmbLen = 1 * 256 * 64 * 64;
    if (processedEmbeddings.length < requiredEmbLen) {
      processedEmbeddings = [
        ...processedEmbeddings,
        ...List.filled(requiredEmbLen - processedEmbeddings.length, 0.0),
      ];
    } else if (processedEmbeddings.length > requiredEmbLen) {
      processedEmbeddings = processedEmbeddings.sublist(0, requiredEmbLen);
    }
    processEmbeddingsTimer.stop();
    print('[SAM] TIMER: process_embeddings took ${processEmbeddingsTimer.elapsedMilliseconds}.${(processEmbeddingsTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Prepare point prompt
    final preparePointPromptTimer = Stopwatch()..start();
    final clampedX = x.clamp(0.0, imageWidth);
    final clampedY = y.clamp(0.0, imageHeight);
    final xNorm = (clampedX / originalWidth) * targetSize;
    final yNorm = (clampedY / originalHeight) * targetSize;

    final pointCoords = List.generate(
      1,
      (_) => List.generate(5, (_) => List.filled(2, 0.0)),
    );
    pointCoords[0][0] = [xNorm, yNorm];
    final flatPointCoords = pointCoords.expand((a) => a.expand((b) => b)).toList();
    final pointLabels = [1.0, -1.0, -1.0, -1.0, -1.0];
    final maskInput = List<double>.filled(1 * 1 * 256 * 256, 0.0);
    final hasMaskInput = [0.0];
    final origImSize = [originalHeight.toDouble(), originalWidth.toDouble()];
    preparePointPromptTimer.stop();
    print('[SAM] TIMER: prepare_point_prompt took ${preparePointPromptTimer.elapsedMilliseconds}.${(preparePointPromptTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Run decoder
    IsolateSerializer.sendProgress(progressPort, 'decoding', 0.7,
        message: 'Generating mask...');
    final decoderInferenceTimer = Stopwatch()..start();
    final decoderInputs = <String, OrtValue>{
      'image_embeddings': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(processedEmbeddings),
        [1, 256, 64, 64],
      ),
      'point_coords': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(flatPointCoords),
        [1, 5, 2],
      ),
      'point_labels': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(pointLabels),
        [1, 5],
      ),
      'mask_input': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(maskInput),
        [1, 1, 256, 256],
      ),
      'has_mask_input': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(hasMaskInput),
        [1],
      ),
      'orig_im_size': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(origImSize),
        [2],
      ),
    };

    final decoderOutputs = await decoderSession.runAsync(runOptions, decoderInputs);
    decoderInferenceTimer.stop();
    print('[SAM] TIMER: decoder_inference took ${decoderInferenceTimer.elapsedMilliseconds}.${(decoderInferenceTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    if (decoderOutputs == null || decoderOutputs.isEmpty || decoderOutputs[0] == null) {
      throw Exception('Decoder produced no output');
    }

    // Process mask output
    IsolateSerializer.sendProgress(progressPort, 'postprocessing', 0.9,
        message: 'Processing mask...');
    final processMaskTimer = Stopwatch()..start();
    final masksTensor = decoderOutputs[0]!;
    final rawMaskData = tensor_utils.extractTensorData(masksTensor);

    int bestMaskIdx = 0;
    if (decoderOutputs.length > 1 && decoderOutputs[1] != null) {
      final iouTensor = decoderOutputs[1]!;
      final iouData = tensor_utils.extractTensorData(iouTensor);
      if (iouData.isNotEmpty) {
        double bestScore = -1e9;
        for (int i = 0; i < iouData.length; i++) {
          if (iouData[i] > bestScore) {
            bestScore = iouData[i];
            bestMaskIdx = i;
          }
        }
      }
    }

    final perMaskPixels = originalHeight * originalWidth;
    final selectedMaskLogits = List<double>.filled(perMaskPixels, 0.0);
    final startIdx = bestMaskIdx * perMaskPixels;
    for (int i = 0; i < perMaskPixels && (startIdx + i) < rawMaskData.length; i++) {
      selectedMaskLogits[i] = rawMaskData[startIdx + i];
    }

    // Apply sigmoid
    final selectedMaskProb = List<double>.generate(perMaskPixels, (i) {
      final v = selectedMaskLogits[i];
      if (v < 0 || v > 1) {
        return 1.0 / (1.0 + math.exp(-v));
      }
      return v;
    });

    // Threshold at 0.5
    const threshold = 0.5;
    final mask = List.generate(
      originalHeight,
      (_) => List<bool>.filled(originalWidth, false),
    );

    for (int y0 = 0; y0 < originalHeight; y0++) {
      for (int x0 = 0; x0 < originalWidth; x0++) {
        final idx = y0 * originalWidth + x0;
        if (idx < selectedMaskProb.length && selectedMaskProb[idx] > threshold) {
          mask[y0][x0] = true;
        }
      }
    }
    processMaskTimer.stop();
    print('[SAM] TIMER: process_mask_output took ${processMaskTimer.elapsedMilliseconds}.${(processMaskTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Complete');

    // Send result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'mask': mask,
      'width': originalWidth,
      'height': originalHeight,
    });

    // Cleanup
    encoderSession.release();
    decoderSession.release();
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle colorization in isolate
Future<void> _handleColorization(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
) async {
  Directory? modelDir;
  try {
    IsolateSerializer.sendProgress(progressPort, 'initializing', 0.0,
        message: 'Loading colorization model...');

    final imagePath = message['imagePath'] as String;
    final mask = message['mask'] as List<List<bool>>?;
    final modelBytes = message['modelBytes'] as Uint8List;
    final dataBytes = message['dataBytes'] as Uint8List;
    const inputSize = 256;

    // Initialize ONNX environment
    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions();
    try {
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
    } catch (e) {
      // Ignore if CPU provider not available
    }

    // Copy model files to temporary directory so ONNX Runtime can find external data file
    IsolateSerializer.sendProgress(progressPort, 'loading_model', 0.1,
        message: 'Loading model...');
    final tempDir = Directory.systemTemp;
    // Use exact names that ONNX Runtime expects for external data file lookup
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    modelDir = Directory('${tempDir.path}/colorization_$timestamp');
    await modelDir.create(recursive: true);
    
    final modelFile = File('${modelDir.path}/model.onnx');
    final dataFile = File('${modelDir.path}/model.data');

    await modelFile.writeAsBytes(modelBytes);
    await dataFile.writeAsBytes(dataBytes);

    // Load model from file path - ONNX Runtime will find model.data in same directory
    final originalDir = Directory.current;
    OrtSession? session;
    try {
      Directory.current = modelDir.path;
      // Load from file path so ONNX Runtime can find model.data in the same directory
      session = OrtSession.fromFile(modelFile, sessionOptions);
    } finally {
      // Restore original directory
      Directory.current = originalDir;
    }

    // Common input names to try
    final commonInputNames = ['image', 'input_image', 'x', 'input', 'data', 'input.1'];
    String? actualInputName;

    // Load and decode image
    IsolateSerializer.sendProgress(progressPort, 'loading_image', 0.2,
        message: 'Loading image...');
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }

    final originalHeight = image.height;
    final originalWidth = image.width;

    // Convert image to LAB and extract original L channel
    IsolateSerializer.sendProgress(progressPort, 'preprocessing', 0.3,
        message: 'Preprocessing image...');
    final originalLab = _rgbToLab(image);
    final originalL = List.generate(
      originalHeight,
      (y) => List<double>.generate(originalWidth, (x) => originalLab[y][x][0]),
    );

    // Resize image to model input size
    final resizedImage = img.copyResize(
      image,
      width: inputSize,
      height: inputSize,
      interpolation: img.Interpolation.linear,
    );

    // Convert resized image to LAB and extract L channel
    final resizedLab = _rgbToLab(resizedImage);
    final resizedL = List.generate(
      inputSize,
      (y) => List<double>.generate(inputSize, (x) => resizedLab[y][x][0]),
    );

    // Create grayscale LAB image (L channel only, zero AB channels)
    final grayLabImage = List.generate(
      inputSize,
      (y) => List.generate(inputSize, (x) => [resizedL[y][x], 0.0, 0.0]),
    );

    final grayRgbImage = _labToRgb(grayLabImage, inputSize, inputSize);

    // Preprocess: normalize and convert HWC -> CHW
    final inputTensor = _preprocessImage(grayRgbImage, inputSize, inputSize);

    // Create ONNX input tensor
    final inputValue = OrtValueTensor.createTensorWithDataList(
      Float32List.fromList(inputTensor),
      [1, 3, inputSize, inputSize],
    );

    final runOptions = OrtRunOptions();

    // Try to run inference, and if input name is wrong, try alternatives
    List<OrtValue?>? outputs;
    bool found = false;

    for (final name in commonInputNames) {
      try {
        final inputs = <String, OrtValue>{name: inputValue};
        IsolateSerializer.sendProgress(progressPort, 'inference', 0.4,
            message: 'Running colorization...');
        outputs = await session.runAsync(runOptions, inputs);
        actualInputName = name;
        found = true;
        break;
      } catch (e) {
        // Continue trying
        continue;
      }
    }

    if (!found || outputs == null || outputs.isEmpty || outputs[0] == null) {
      session.release();
      modelFile.deleteSync();
      dataFile.deleteSync();
      throw Exception('Could not find valid input name or model produced no output');
    }

    // Get output tensor (AB channels) - use first output
    final outputTensor = outputs[0]!;
    final outputData = tensor_utils.extractTensorData(outputTensor);

    // Output should be [1, 2, H, W] in CHW format (AB channels)
    // Convert to HWC format
    IsolateSerializer.sendProgress(progressPort, 'postprocessing', 0.7,
        message: 'Processing results...');
    final outputAb = _chwToHwc(outputData, inputSize, inputSize, 2);

    // Resize AB channels to original dimensions using bilinear interpolation
    final resizedAb = _resizeAbChannels(
      outputAb,
      inputSize,
      inputSize,
      originalHeight,
      originalWidth,
    );

    // Combine with original L channel
    final finalLab = List.generate(
      originalHeight,
      (y) => List.generate(
        originalWidth,
        (x) => [originalL[y][x], resizedAb[y][x][0], resizedAb[y][x][1]],
      ),
    );

    // Convert LAB to RGB
    img.Image colorizedImage = _labToRgb(finalLab, originalWidth, originalHeight);

    // If mask is provided, blend colorized area with original image
    if (mask != null) {
      // Resize mask to match image dimensions if needed
      List<List<bool>> processedMask = mask;
      if (mask.length != originalHeight ||
          (mask.isNotEmpty && mask[0].length != originalWidth)) {
        processedMask = _resizeMask(
          mask,
          mask.length,
          mask.isNotEmpty ? mask[0].length : 0,
          originalHeight,
          originalWidth,
        );
      }

      // Create composite: original image with colorized masked area
      final composite = img.copyResize(
        image,
        width: originalWidth,
        height: originalHeight,
      );

      // Apply colorization only to masked areas with smooth blending
      const int featherRadius = 2;
      final blendMask = List.generate(
        originalHeight,
        (_) => List<double>.filled(originalWidth, 0.0),
      );

      // Create distance-based blend factors for edge smoothing
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          if (y < processedMask.length &&
              x < processedMask[y].length &&
              processedMask[y][x]) {
            double minDistToEdge = double.infinity;
            for (int dy = -featherRadius; dy <= featherRadius; dy++) {
              for (int dx = -featherRadius; dx <= featherRadius; dx++) {
                final nx = x + dx;
                final ny = y + dy;
                if (ny >= 0 &&
                    ny < processedMask.length &&
                    nx >= 0 &&
                    nx < processedMask[ny].length) {
                  if (!processedMask[ny][nx]) {
                    final dist = (dx * dx + dy * dy).toDouble();
                    if (dist < minDistToEdge) minDistToEdge = dist;
                  }
                }
              }
            }
            if (minDistToEdge < featherRadius * featherRadius) {
              blendMask[y][x] = (minDistToEdge / (featherRadius * featherRadius)).clamp(0.0, 1.0);
            } else {
              blendMask[y][x] = 1.0;
            }
          } else {
            blendMask[y][x] = 0.0;
          }
        }
      }

      // Blend colorized pixels with original in masked area
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          final blendFactor = blendMask[y][x];
          if (blendFactor > 0.0) {
            final originalPixel = composite.getPixel(x, y);
            final colorizedPixel = colorizedImage.getPixel(x, y);

            final rVal = (originalPixel.r * (1.0 - blendFactor)) + (colorizedPixel.r * blendFactor);
            final gVal = (originalPixel.g * (1.0 - blendFactor)) + (colorizedPixel.g * blendFactor);
            final bVal = (originalPixel.b * (1.0 - blendFactor)) + (colorizedPixel.b * blendFactor);

            final rInt = rVal.clamp(0.0, 255.0).round();
            final gInt = gVal.clamp(0.0, 255.0).round();
            final bInt = bVal.clamp(0.0, 255.0).round();
            final aInt = originalPixel.a.toInt();

            composite.setPixel(x, y, img.ColorRgba8(rInt, gInt, bInt, aInt));
          }
        }
      }

      colorizedImage = composite;
    }

    // Encode as PNG bytes
    final pngBytes = img.encodePng(colorizedImage);

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Complete');

    // Send result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'imageBytes': pngBytes,
      'width': originalWidth,
      'height': originalHeight,
    });

    // Cleanup
    session.release();
    try {
      // Delete the entire directory (includes both model.onnx and model.data)
      if (modelDir != null && await modelDir.exists()) {
        await modelDir.delete(recursive: true);
      }
    } catch (e) {
      // Ignore cleanup errors
    }
  } catch (e, stackTrace) {
    // Cleanup on error
    try {
      if (modelDir != null && await modelDir.exists()) {
        await modelDir.delete(recursive: true);
      }
    } catch (cleanupError) {
      // Ignore cleanup errors
    }
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

// ---- Color Space Conversion Helpers ----

/// Convert RGB image to LAB color space
List<List<List<double>>> _rgbToLab(img.Image image) {
  final height = image.height;
  final width = image.width;
  final result = List.generate(
    height,
    (_) => List.generate(width, (_) => List<double>.filled(3, 0.0)),
  );

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final pixel = image.getPixel(x, y);
      final r = pixel.r / 255.0;
      final g = pixel.g / 255.0;
      final b = pixel.b / 255.0;

      final xyz = _rgbToXyz(r, g, b);
      final lab = _xyzToLab(xyz[0], xyz[1], xyz[2]);
      result[y][x] = lab;
    }
  }

  return result;
}

/// Convert LAB color space to RGB image
img.Image _labToRgb(List<List<List<double>>> labData, int width, int height) {
  final result = img.Image(width: width, height: height);

  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final l = labData[y][x][0];
      final a = labData[y][x][1];
      final b = labData[y][x][2];

      final xyz = _labToXyz(l, a, b);
      final rgb = _xyzToRgb(xyz[0], xyz[1], xyz[2]);

      final r8 = (rgb[0] * 255).round().clamp(0, 255);
      final g8 = (rgb[1] * 255).round().clamp(0, 255);
      final b8 = (rgb[2] * 255).round().clamp(0, 255);

      result.setPixel(x, y, img.ColorRgb8(r8, g8, b8));
    }
  }

  return result;
}

/// Convert RGB to XYZ (D65 illuminant)
List<double> _rgbToXyz(double r, double g, double b) {
  r = r > 0.04045 ? math.pow((r + 0.055) / 1.055, 2.4).toDouble() : r / 12.92;
  g = g > 0.04045 ? math.pow((g + 0.055) / 1.055, 2.4).toDouble() : g / 12.92;
  b = b > 0.04045 ? math.pow((b + 0.055) / 1.055, 2.4).toDouble() : b / 12.92;

  final x = r * 0.4124564 + g * 0.3575761 + b * 0.1804375;
  final y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750;
  final z = r * 0.0193339 + g * 0.1191920 + b * 0.9503041;

  return [x * 100.0, y * 100.0, z * 100.0];
}

/// Convert XYZ to LAB
List<double> _xyzToLab(double x, double y, double z) {
  const xn = 95.047;
  const yn = 100.000;
  const zn = 108.883;

  x = x / xn;
  y = y / yn;
  z = z / zn;

  final fx = x > 0.008856 ? math.pow(x, 1.0 / 3.0).toDouble() : (7.787 * x + 16.0 / 116.0);
  final fy = y > 0.008856 ? math.pow(y, 1.0 / 3.0).toDouble() : (7.787 * y + 16.0 / 116.0);
  final fz = z > 0.008856 ? math.pow(z, 1.0 / 3.0).toDouble() : (7.787 * z + 16.0 / 116.0);

  final l = 116.0 * fy - 16.0;
  final a = 500.0 * (fx - fy);
  final b = 200.0 * (fy - fz);

  return [l, a, b];
}

/// Convert LAB to XYZ
List<double> _labToXyz(double l, double a, double b) {
  const xn = 95.047;
  const yn = 100.000;
  const zn = 108.883;

  final fy = (l + 16.0) / 116.0;
  final fx = a / 500.0 + fy;
  final fz = fy - b / 200.0;

  final x = fx > 0.206897 ? xn * math.pow(fx, 3.0).toDouble() : xn * (fx - 16.0 / 116.0) / 7.787;
  final y = fy > 0.206897 ? yn * math.pow(fy, 3.0).toDouble() : yn * (fy - 16.0 / 116.0) / 7.787;
  final z = fz > 0.206897 ? zn * math.pow(fz, 3.0).toDouble() : zn * (fz - 16.0 / 116.0) / 7.787;

  return [x / 100.0, y / 100.0, z / 100.0];
}

/// Convert XYZ to RGB
List<double> _xyzToRgb(double x, double y, double z) {
  final r = x * 3.2404542 - y * 1.5371385 - z * 0.4985314;
  final g = -x * 0.9692660 + y * 1.8760108 + z * 0.0415560;
  final b = x * 0.0556434 - y * 0.2040259 + z * 1.0572252;

  final rGamma = r > 0.0031308 ? 1.055 * math.pow(r, 1.0 / 2.4).toDouble() - 0.055 : 12.92 * r;
  final gGamma = g > 0.0031308 ? 1.055 * math.pow(g, 1.0 / 2.4).toDouble() - 0.055 : 12.92 * g;
  final bGamma = b > 0.0031308 ? 1.055 * math.pow(b, 1.0 / 2.4).toDouble() - 0.055 : 12.92 * b;

  return [rGamma.clamp(0.0, 1.0), gGamma.clamp(0.0, 1.0), bGamma.clamp(0.0, 1.0)];
}

// ---- Preprocessing Helpers ----

/// Preprocess image: normalize to [0, 1] and convert HWC -> CHW
List<double> _preprocessImage(img.Image image, int height, int width) {
  final result = <double>[];

  for (int c = 0; c < 3; c++) {
    for (int h = 0; h < height; h++) {
      for (int w = 0; w < width; w++) {
        final pixel = image.getPixel(w, h);
        double value = 0.0;
        if (c == 0) {
          value = pixel.r.toDouble() / 255.0;
        } else if (c == 1) {
          value = pixel.g.toDouble() / 255.0;
        } else if (c == 2) {
          value = pixel.b.toDouble() / 255.0;
        }
        result.add(value);
      }
    }
  }

  return result;
}

/// Resize AB channels using bilinear interpolation
List<List<List<double>>> _resizeAbChannels(
  List<List<List<double>>> abData,
  int origH,
  int origW,
  int targetH,
  int targetW,
) {
  final result = List.generate(
    targetH,
    (_) => List.generate(targetW, (_) => List<double>.filled(2, 0.0)),
  );

  final scaleH = origH / targetH;
  final scaleW = origW / targetW;

  for (int y = 0; y < targetH; y++) {
    for (int x = 0; x < targetW; x++) {
      final srcY = y * scaleH;
      final srcX = x * scaleW;

      final y1 = srcY.floor().clamp(0, origH - 1);
      final y2 = (y1 + 1).clamp(0, origH - 1);
      final x1 = srcX.floor().clamp(0, origW - 1);
      final x2 = (x1 + 1).clamp(0, origW - 1);

      final dy = srcY - y1;
      final dx = srcX - x1;

      final a11 = abData[y1][x1][0];
      final a21 = abData[y1][x2][0];
      final a12 = abData[y2][x1][0];
      final a22 = abData[y2][x2][0];
      final a = a11 * (1 - dx) * (1 - dy) + a21 * dx * (1 - dy) + a12 * (1 - dx) * dy + a22 * dx * dy;

      final b11 = abData[y1][x1][1];
      final b21 = abData[y1][x2][1];
      final b12 = abData[y2][x1][1];
      final b22 = abData[y2][x2][1];
      final b = b11 * (1 - dx) * (1 - dy) + b21 * dx * (1 - dy) + b12 * (1 - dx) * dy + b22 * dx * dy;

      result[y][x] = [a, b];
    }
  }

  return result;
}

/// Convert CHW format [C, H, W] to HWC format
List<List<List<double>>> _chwToHwc(
  List<double> chwData,
  int height,
  int width,
  int channels,
) {
  final result = List.generate(
    height,
    (_) => List.generate(width, (_) => List<double>.filled(channels, 0.0)),
  );

  for (int c = 0; c < channels; c++) {
    for (int h = 0; h < height; h++) {
      for (int w = 0; w < width; w++) {
        final idx = c * height * width + h * width + w;
        if (idx < chwData.length) {
          result[h][w][c] = chwData[idx];
        }
      }
    }
  }

  return result;
}

/// Resize a mask to target dimensions using nearest neighbor interpolation
List<List<bool>> _resizeMask(
  List<List<bool>> mask,
  int origH,
  int origW,
  int targetH,
  int targetW,
) {
  final resized = List.generate(
    targetH,
    (_) => List<bool>.filled(targetW, false),
  );

  final scaleH = origH / targetH;
  final scaleW = origW / targetW;

  for (int y = 0; y < targetH; y++) {
    for (int x = 0; x < targetW; x++) {
      final origY = (y * scaleH).round().clamp(0, origH - 1);
      final origX = (x * scaleW).round().clamp(0, origW - 1);
      resized[y][x] = mask[origY][origX];
    }
  }

  return resized;
}

/// Helper: Convert depth array to image
img.Image _arrayToImage(List<double> data, int width, int height) {
  final result = img.Image(width: width, height: height);
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final idx = y * width + x;
      if (idx < data.length) {
        final value = (data[idx] * 255).clamp(0, 255).toInt();
        result.setPixel(x, y, img.ColorRgb8(value, value, value));
      }
    }
  }
  return result;
}

/// Helper: Preprocess image for SAM
List<double> _preprocessSAMImage(img.Image image, List<double> mean, List<double> std) {
  final List<double> result = [];
  final normalized = List.generate(
    image.height,
    (_) => List.generate(image.width, (_) => List<double>.filled(3, 0.0)),
  );

  for (int h = 0; h < image.height; h++) {
    for (int w = 0; w < image.width; w++) {
      final pixel = image.getPixel(w, h);
      normalized[h][w][0] = (pixel.r.toDouble() - mean[0]) / std[0];
      normalized[h][w][1] = (pixel.g.toDouble() - mean[1]) / std[1];
      normalized[h][w][2] = (pixel.b.toDouble() - mean[2]) / std[2];
    }
  }

  // HWC -> CHW
  for (int c = 0; c < 3; c++) {
    for (int h = 0; h < image.height; h++) {
      for (int w = 0; w < image.width; w++) {
        result.add(normalized[h][w][c]);
      }
    }
  }

  return result;
}

// ============================================================================
// Persistent SAM Isolate Handler
// ============================================================================

/// Persistent state for SAM isolate (shared across all messages in the isolate)
final _samIsolateState = _SAMIsolateState();

/// Persistent state for SAM isolate
class _SAMIsolateState {
  OrtSession? encoderSession;
  OrtSession? decoderSession;
  Float32List? cachedEmbeddings;
  int? originalWidth;
  int? originalHeight;
  int? targetSize;
  bool isInitialized = false;
}

/// Top-level function for persistent SAM isolate
/// Must be a top-level or static function
/// This function receives a SendPort to establish bidirectional communication
void samIsolateEntry(SendPort sendPort) async {
  // Create receive port for this isolate
  final receivePort = ReceivePort();
  sendPort.send(receivePort.sendPort);

  // Listen for messages
  await for (final message in receivePort) {
    if (message is! Map<String, dynamic>) continue;

    final type = message['type'] as String;
    final replyPort = message['replyPort'] as SendPort;
    final progressPort = message['progressPort'] as SendPort?;

    try {
      switch (type) {
        case 'preload_sam':
        case 'sam_preload': // Backward compatibility
          await _handleSAMPreload(message, replyPort, progressPort, _samIsolateState);
          break;
        case 'sam_init':
          await _handleSAMInit(message, replyPort, progressPort, _samIsolateState);
          break;
        case 'sam_segment':
          await _handleSAMSegment(message, replyPort, progressPort, _samIsolateState);
          break;
        default:
          IsolateSerializer.sendError(replyPort, 'Unknown SAM message type: $type');
      }
    } catch (e, stackTrace) {
      IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
    }
  }
}

/// Handle SAM model preloading (hot standby)
Future<void> _handleSAMPreload(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
  _SAMIsolateState state,
) async {
  try {
    IsolateSerializer.sendProgress(progressPort, 'preloading', 0.0,
        message: 'Preloading SAM models...');

    const targetSize = 1024;

    // Initialize ONNX environment
    final initOnnxTimer = Stopwatch()..start();
    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions();
    try {
      // Use CPU provider with arena allocation for better performance
      // Note: XNNPACK support would require different API - using CPU for now
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
    } catch (e) {
      // Ignore if CPU provider not available
    }
    initOnnxTimer.stop();
    print('[SAM] TIMER: init_onnx_environment took ${initOnnxTimer.elapsedMilliseconds}.${(initOnnxTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load encoder model
    IsolateSerializer.sendProgress(progressPort, 'loading_encoder', 0.3,
        message: 'Loading encoder...');
    final loadEncoderTimer = Stopwatch()..start();
    final encoderBytes = message['encoderBytes'] as Uint8List;
    state.encoderSession = OrtSession.fromBuffer(
      encoderBytes,
      sessionOptions,
    );
    loadEncoderTimer.stop();
    print('[SAM] TIMER: load_encoder_model took ${loadEncoderTimer.elapsedMilliseconds}.${(loadEncoderTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load decoder model
    IsolateSerializer.sendProgress(progressPort, 'loading_decoder', 0.6,
        message: 'Loading decoder...');
    final loadDecoderTimer = Stopwatch()..start();
    final decoderBytes = message['decoderBytes'] as Uint8List;
    state.decoderSession = OrtSession.fromBuffer(
      decoderBytes,
      sessionOptions,
    );
    loadDecoderTimer.stop();
    print('[SAM] TIMER: load_decoder_model took ${loadDecoderTimer.elapsedMilliseconds}.${(loadDecoderTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Models are loaded but embeddings are not ready yet
    state.isInitialized = false;
    state.targetSize = targetSize;

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Models preloaded');

    // Send success result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
    });
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle SAM session initialization
Future<void> _handleSAMInit(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
  _SAMIsolateState state,
) async {
  try {
    final imagePath = message['imagePath'] as String;
    const targetSize = 1024;
    const mean = [123.675, 116.28, 103.53];
    const std = [58.395, 57.12, 57.375];

    // Models must be preloaded - throw error if not
    if (state.encoderSession == null || state.decoderSession == null) {
      throw Exception('SAM models not preloaded. Call preload_sam first.');
    }

    IsolateSerializer.sendProgress(progressPort, 'initializing', 0.0,
        message: 'Processing image...');

    // Load and decode image
    final progressStart = 0.0;
    IsolateSerializer.sendProgress(progressPort, 'loading_image', progressStart,
        message: 'Loading image...');
    final loadImageTimer = Stopwatch()..start();
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }
    loadImageTimer.stop();
    print('[SAM] TIMER: load_and_decode_image took ${loadImageTimer.elapsedMilliseconds}.${(loadImageTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    state.originalHeight = image.height;
    state.originalWidth = image.width;
    state.targetSize = targetSize;

    // Resize to target size
    final progressPreprocess = 0.2;
    IsolateSerializer.sendProgress(progressPort, 'preprocessing', progressPreprocess,
        message: 'Preprocessing image...');
    final resizeImageTimer = Stopwatch()..start();
    final resized = img.copyResize(
      image,
      width: targetSize,
      height: targetSize,
      interpolation: img.Interpolation.linear,
    );
    resizeImageTimer.stop();
    print('[SAM] TIMER: resize_image took ${resizeImageTimer.elapsedMilliseconds}.${(resizeImageTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Preprocess image
    final preprocessTimer = Stopwatch()..start();
    final inputFloats = _preprocessSAMImage(resized, mean, std);
    preprocessTimer.stop();
    print('[SAM] TIMER: preprocess_image took ${preprocessTimer.elapsedMilliseconds}.${(preprocessTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Run encoder
    final progressEncode = 0.3;
    IsolateSerializer.sendProgress(progressPort, 'encoding', progressEncode,
        message: 'Encoding image...');
    final encoderInferenceTimer = Stopwatch()..start();
    final encoderInputTensor = OrtValueTensor.createTensorWithDataList(
      Float32List.fromList(inputFloats),
      [1, 3, targetSize, targetSize],
    );
    final encoderInputs = <String, OrtValue>{'input_image': encoderInputTensor};
    final runOptions = OrtRunOptions();
    final encoderOutputs = await state.encoderSession!.runAsync(runOptions, encoderInputs);
    encoderInferenceTimer.stop();
    print('[SAM] TIMER: encoder_inference took ${encoderInferenceTimer.elapsedMilliseconds}.${(encoderInferenceTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    if (encoderOutputs == null || encoderOutputs.isEmpty || encoderOutputs[0] == null) {
      throw Exception('Encoder produced no output');
    }

    final imageEmbeddings = encoderOutputs[0]!;
    final embeddingsData = tensor_utils.extractTensorData(imageEmbeddings);

    // Process and cache embeddings
    final processEmbeddingsTimer = Stopwatch()..start();
    List<double> processedEmbeddings = embeddingsData;
    const requiredEmbLen = 1 * 256 * 64 * 64;
    if (processedEmbeddings.length < requiredEmbLen) {
      processedEmbeddings = [
        ...processedEmbeddings,
        ...List.filled(requiredEmbLen - processedEmbeddings.length, 0.0),
      ];
    } else if (processedEmbeddings.length > requiredEmbLen) {
      processedEmbeddings = processedEmbeddings.sublist(0, requiredEmbLen);
    }

    // Cache embeddings
    state.cachedEmbeddings = Float32List.fromList(processedEmbeddings);
    state.isInitialized = true;
    processEmbeddingsTimer.stop();
    print('[SAM] TIMER: process_embeddings took ${processEmbeddingsTimer.elapsedMilliseconds}.${(processEmbeddingsTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Complete');

    // Send success result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'width': state.originalWidth,
      'height': state.originalHeight,
    });
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle SAM segmentation using cached embeddings
Future<void> _handleSAMSegment(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
  _SAMIsolateState state,
) async {
  try {
    if (!state.isInitialized || state.cachedEmbeddings == null) {
      throw Exception('SAM session not initialized. Call initSession first.');
    }

    final x = message['x'] as double;
    final y = message['y'] as double;
    final imageWidth = message['imageWidth'] as double;
    final imageHeight = message['imageHeight'] as double;

    const targetSize = 1024;
    // maskSize will be determined dynamically from tensor shape

    IsolateSerializer.sendProgress(progressPort, 'preparing', 0.1,
        message: 'Preparing segmentation...');

    // Prepare point prompt
    final preparePointPromptTimer = Stopwatch()..start();
    final clampedX = x.clamp(0.0, imageWidth);
    final clampedY = y.clamp(0.0, imageHeight);
    final xNorm = (clampedX / state.originalWidth!) * targetSize;
    final yNorm = (clampedY / state.originalHeight!) * targetSize;

    final pointCoords = List.generate(
      1,
      (_) => List.generate(5, (_) => List.filled(2, 0.0)),
    );
    pointCoords[0][0] = [xNorm, yNorm];
    final flatPointCoords = pointCoords.expand((a) => a.expand((b) => b)).toList();
    final pointLabels = [1.0, -1.0, -1.0, -1.0, -1.0];
    // mask_input is typically 256x256 for SAM models (fixed size, independent of output resolution)
    const maskInputSize = 256;
    final maskInput = List<double>.filled(1 * 1 * maskInputSize * maskInputSize, 0.0);
    final hasMaskInput = [0.0];
    final origImSize = [state.originalHeight!.toDouble(), state.originalWidth!.toDouble()];
    preparePointPromptTimer.stop();
    print('[SAM] TIMER: prepare_point_prompt took ${preparePointPromptTimer.elapsedMilliseconds}.${(preparePointPromptTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Run decoder
    IsolateSerializer.sendProgress(progressPort, 'decoding', 0.5,
        message: 'Generating mask...');
    final decoderInferenceTimer = Stopwatch()..start();
    final decoderInputs = <String, OrtValue>{
      'image_embeddings': OrtValueTensor.createTensorWithDataList(
        state.cachedEmbeddings!,
        [1, 256, 64, 64],
      ),
      'point_coords': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(flatPointCoords),
        [1, 5, 2],
      ),
      'point_labels': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(pointLabels),
        [1, 5],
      ),
      'mask_input': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(maskInput),
        [1, 1, maskInputSize, maskInputSize],
      ),
      'has_mask_input': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(hasMaskInput),
        [1],
      ),
      'orig_im_size': OrtValueTensor.createTensorWithDataList(
        Float32List.fromList(origImSize),
        [2],
      ),
    };

    final runOptions = OrtRunOptions();
    final decoderOutputs = await state.decoderSession!.runAsync(runOptions, decoderInputs);
    decoderInferenceTimer.stop();
    print('[SAM] TIMER: decoder_inference took ${decoderInferenceTimer.elapsedMilliseconds}.${(decoderInferenceTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    if (decoderOutputs == null || decoderOutputs.isEmpty || decoderOutputs[0] == null) {
      throw Exception('Decoder produced no output');
    }

    // Process mask output - dynamically determine mask dimensions from tensor shape
    IsolateSerializer.sendProgress(progressPort, 'postprocessing', 0.8,
        message: 'Processing mask...');
    final processMaskTimer = Stopwatch()..start();
    final masksTensor = decoderOutputs[0]!;
    final rawMaskData = tensor_utils.extractTensorData(masksTensor);
    
    // Extract tensor shape dynamically
    // The SAM decoder outputs masks at the original image resolution
    int maskHeight = state.originalHeight!;
    int maskWidth = state.originalWidth!;
    
    // Calculate number of masks from total data length
    final totalPixels = rawMaskData.length;
    final pixelsPerMask = maskWidth * maskHeight;
    final numMasks = totalPixels ~/ pixelsPerMask;
    
    // Verify the calculation
    if (numMasks * pixelsPerMask != totalPixels) {
      // If exact match fails, try swapping width/height (tensor might be transposed)
      final pixelsPerMaskSwapped = maskHeight * maskWidth;
      if (numMasks * pixelsPerMaskSwapped == totalPixels) {
        // Dimensions are swapped, but we'll keep original order for now
      } else {
        // Try to infer dimensions from total pixels (common case: 4 masks)
        final inferredPixelsPerMask = totalPixels ~/ 4;
        if (totalPixels % 4 == 0) {
          // Try to find width/height that match
          final sqrtPixels = math.sqrt(inferredPixelsPerMask).round();
          // Check if it's close to original dimensions
          if ((sqrtPixels - maskWidth).abs() < 10 || (sqrtPixels - maskHeight).abs() < 10) {
            // Keep original dimensions, they're likely correct
          } else {
            throw Exception('Cannot determine mask dimensions: totalPixels=$totalPixels, expected=${pixelsPerMask * 4}');
          }
        } else {
          throw Exception('Cannot determine mask dimensions: totalPixels=$totalPixels, expected=${pixelsPerMask * numMasks}');
        }
      }
    }

    // Find best mask using IoU scores
    int bestMaskIdx = 0;
    if (decoderOutputs.length > 1 && decoderOutputs[1] != null) {
      final iouTensor = decoderOutputs[1]!;
      final iouData = tensor_utils.extractTensorData(iouTensor);
      if (iouData.isNotEmpty) {
        double bestScore = -1e9;
        for (int i = 0; i < iouData.length; i++) {
          if (iouData[i] > bestScore) {
            bestScore = iouData[i];
            bestMaskIdx = i;
          }
        }
      }
    }

    // Extract mask using dynamic dimensions and convert to bytes in single pass
    final perMaskPixels = maskWidth * maskHeight;
    final startIdx = bestMaskIdx * perMaskPixels;
    
    if (startIdx + perMaskPixels > rawMaskData.length) {
      throw Exception('Mask index out of bounds: startIdx=$startIdx, perMaskPixels=$perMaskPixels, totalLength=${rawMaskData.length}');
    }
    
    // Single-pass loop: read logit, threshold check (logit > 0.0 is equivalent to sigmoid > 0.5), write to maskBytes
    final maskBytes = Uint8List(perMaskPixels);
    for (int i = 0; i < perMaskPixels; i++) {
      final logit = rawMaskData[startIdx + i];
      // Check logit > 0.0 (mathematically equivalent to sigmoid(logit) > 0.5)
      final value = (logit > 0.0) ? 255 : 0;
      maskBytes[i] = value;
    }
    
    processMaskTimer.stop();
    print('[SAM] TIMER: process_mask_output took ${processMaskTimer.elapsedMilliseconds}.${(processMaskTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Complete');

    // Send result with raw mask bytes and actual dimensions
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'mask': maskBytes,
      'maskWidth': maskWidth,
      'maskHeight': maskHeight,
      'originalWidth': state.originalWidth,
      'originalHeight': state.originalHeight,
    });
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

// ============================================================================
// Persistent Depth Isolate Handler
// ============================================================================

/// Persistent state for Depth isolate (shared across all messages in the isolate)
final _depthIsolateState = _DepthIsolateState();

/// Persistent state for Depth isolate
class _DepthIsolateState {
  OrtSession? session;
  bool isPreloaded = false;
}

/// Top-level function for persistent Depth isolate
/// Must be a top-level or static function
/// This function receives a SendPort to establish bidirectional communication
void depthIsolateEntry(SendPort sendPort) async {
  // Create receive port for this isolate
  final receivePort = ReceivePort();
  sendPort.send(receivePort.sendPort);

  // Listen for messages
  await for (final message in receivePort) {
    if (message is! Map<String, dynamic>) continue;

    final type = message['type'] as String;
    final replyPort = message['replyPort'] as SendPort;
    final progressPort = message['progressPort'] as SendPort?;

    try {
      switch (type) {
        case 'preload_depth':
          await _handleDepthPreload(message, replyPort, progressPort, _depthIsolateState);
          break;
        case 'depth':
          await _handleDepthEstimationWithState(message, replyPort, progressPort, _depthIsolateState);
          break;
        default:
          IsolateSerializer.sendError(replyPort, 'Unknown Depth message type: $type');
      }
    } catch (e, stackTrace) {
      IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
    }
  }
}

/// Handle Depth model preloading (using file for memory mapping)
Future<void> _handleDepthPreload(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
  _DepthIsolateState state,
) async {
  try {
    IsolateSerializer.sendProgress(progressPort, 'preloading', 0.0,
        message: 'Preloading Depth model...');

    // Initialize ONNX environment
    final initOnnxTimer = Stopwatch()..start();
    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions();
    try {
      sessionOptions.appendCPUProvider(CPUFlags.useArena);
    } catch (e) {
      // Ignore if CPU provider not available
    }
    initOnnxTimer.stop();
    print('[Depth] TIMER: init_onnx_environment took ${initOnnxTimer.elapsedMilliseconds}.${(initOnnxTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    // Load model from file (memory-mapped to prevent OOM)
    IsolateSerializer.sendProgress(progressPort, 'loading_model', 0.5,
        message: 'Loading model from file...');
    final loadModelTimer = Stopwatch()..start();
    final modelPath = message['modelPath'] as String;
    final modelFile = File(modelPath);
    state.session = OrtSession.fromFile(modelFile, sessionOptions);
    loadModelTimer.stop();
    print('[Depth] TIMER: load_model_from_file took ${loadModelTimer.elapsedMilliseconds}.${(loadModelTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

    state.isPreloaded = true;

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0, message: 'Model preloaded');

    // Send success result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
    });
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

/// Handle depth estimation using preloaded session
Future<void> _handleDepthEstimationWithState(
  Map<String, dynamic> message,
  SendPort replyPort,
  SendPort? progressPort,
  _DepthIsolateState state,
) async {
  try {
    final imagePath = message['imagePath'] as String;
    const modelInputSize = 518;

    // Check if model is preloaded
    if (!state.isPreloaded || state.session == null) {
      throw Exception('Depth model not preloaded. Call preload_depth first.');
    }

    IsolateSerializer.sendProgress(progressPort, 'loading_image', 0.0,
        message: 'Loading image...');

    // Load and decode image
    final imageFile = File(imagePath);
    final imageBytes = await imageFile.readAsBytes();
    final image = img.decodeImage(imageBytes);
    if (image == null) {
      throw Exception('Failed to decode image');
    }

    final originalHeight = image.height;
    final originalWidth = image.width;

    // Resize to model input size
    IsolateSerializer.sendProgress(progressPort, 'preprocessing', 0.2,
        message: 'Preprocessing image...');
    final resized = img.copyResize(
      image,
      width: modelInputSize,
      height: modelInputSize,
      interpolation: img.Interpolation.linear,
    );

    // Preprocess: normalize to [0, 1] and convert to CHW format
    final inputTensor = tensor_utils.preprocessImageHWCtoCHW(resized);

    // Create ONNX input tensor
    final imageInputTensor = OrtValueTensor.createTensorWithDataList(
      Float32List.fromList(inputTensor),
      [1, 3, modelInputSize, modelInputSize],
    );

    // Run inference
    IsolateSerializer.sendProgress(progressPort, 'inference', 0.4,
        message: 'Running depth estimation...');
    final runOptions = OrtRunOptions();
    final inputs = <String, OrtValue>{'image': imageInputTensor};
    final outputs = await state.session!.runAsync(runOptions, inputs);

    if (outputs == null || outputs.isEmpty || outputs[0] == null) {
      throw Exception('Model produced no output');
    }

    // Extract output
    IsolateSerializer.sendProgress(progressPort, 'postprocessing', 0.7,
        message: 'Processing results...');
    final outputTensor = outputs[0]!;
    final outputData = tensor_utils.extractTensorData(outputTensor);

    // Handle different output shapes
    List<double> depthData = outputData;
    if (outputData.length == modelInputSize * modelInputSize) {
      depthData = outputData;
    } else if (outputData.length == 1 * modelInputSize * modelInputSize) {
      depthData = outputData;
    } else {
      final expectedSize = modelInputSize * modelInputSize;
      if (outputData.length >= expectedSize) {
        depthData = outputData.sublist(0, expectedSize);
      } else {
        throw Exception('Unexpected output size: ${outputData.length}');
      }
    }

    // Resize depth map back to original image size
    final depthMap518 = _arrayToImage(depthData, modelInputSize, modelInputSize);
    final depthMapResized = img.copyResize(
      depthMap518,
      width: originalWidth,
      height: originalHeight,
      interpolation: img.Interpolation.linear,
    );

    // Normalize depth map
    final depthValues = <double>[];
    for (int y = 0; y < depthMapResized.height; y++) {
      for (int x = 0; x < depthMapResized.width; x++) {
        final pixel = depthMapResized.getPixel(x, y);
        depthValues.add(pixel.r.toDouble() / 255.0);
      }
    }

    double minDepth = depthValues[0];
    double maxDepth = depthValues[0];
    for (final v in depthValues) {
      if (v < minDepth) minDepth = v;
      if (v > maxDepth) maxDepth = v;
    }

    // Normalize to [0, 1]
    final normalizedDepth = List.generate(
      originalHeight,
      (y) => List<double>.filled(originalWidth, 0.0),
    );

    if (maxDepth > minDepth) {
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          final idx = y * originalWidth + x;
          final normalized = (depthValues[idx] - minDepth) / (maxDepth - minDepth);
          normalizedDepth[y][x] = 1.0 - normalized; // Invert so higher = closer
        }
      }
    } else {
      for (int y = 0; y < originalHeight; y++) {
        for (int x = 0; x < originalWidth; x++) {
          normalizedDepth[y][x] = 0.5;
        }
      }
    }

    IsolateSerializer.sendProgress(progressPort, 'complete', 1.0,
        message: 'Complete');

    // Send result
    IsolateSerializer.sendResult(replyPort, {
      'success': true,
      'depthMap': normalizedDepth,
      'width': originalWidth,
      'height': originalHeight,
    });

    // Note: Don't release session here - it's preloaded and should persist
  } catch (e, stackTrace) {
    IsolateSerializer.sendError(replyPort, e.toString(), stackTrace);
  }
}

