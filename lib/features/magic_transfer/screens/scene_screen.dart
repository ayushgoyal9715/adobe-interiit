// Scene Screen
// - Top header with undo/redo buttons, "Scene" title
// - Large canvas/preview area for image and mask overlay
// - Scene mode UI with input mode toggle, prompt input, masking controls, and transfer button
// - FeatureActionBar for save/cancel at bottom

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../../../core/widgets/headers/editor_header.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/widgets/image_canvas.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/models/image_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../agent/widgets/agent_plan_stepper.dart';
import '../../../core/services/cosxl_service.dart';
import '../../../core/services/sam_service.dart';
import '../../../core/services/text_extractor_service.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/models/feature_state_cache.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/mask_utils.dart';
import '../../../core/utils/coordinate_utils.dart';
import '../widgets/scene_mode_ui.dart';
import '../widgets/mask_painter.dart';

class SceneScreen extends StatefulWidget {
  final NavTab selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onBack;
  final ImageState imageState;
  final bool isAgentMode;
  final Map<String, dynamic>? agentStepParams;
  final VoidCallback? onAgentNext;
  final VoidCallback? onAgentSkip;
  final VoidCallback? onAgentPrevious;
  final VoidCallback? onExitAgentMode;
  final VoidCallback? onExitAgentModeWithReset;

  const SceneScreen({
    super.key,
    required this.selectedTab,
    required this.imageState,
    this.onTabTap,
    this.onSearchTap,
    this.onBack,
    this.isAgentMode = false,
    this.agentStepParams,
    this.onAgentNext,
    this.onAgentSkip,
    this.onAgentPrevious,
    this.onExitAgentMode,
    this.onExitAgentModeWithReset,
  });

  @override
  State<SceneScreen> createState() => _SceneScreenState();
}

class _SceneScreenState extends State<SceneScreen> {
  final TextEditingController _promptController = TextEditingController();
  bool _isProcessing = false;
  bool _isProcessingSceneTransfer = false; // Lock to prevent concurrent execution
  String? _errorMessage;

  // Input mode: 'text' or 'reference'
  String _inputMode = 'text';
  File? _referenceImage;

  // Mask state
  List<List<bool>>? _currentMask;
  bool _maskingEnabled = false;
  bool _isCreatingMask = false;
  final GlobalKey _imageKey = GlobalKey();
  ui.Image? _maskOverlayImage;
  String _applyMode = 'object'; // 'object' or 'background'

  // SAM service instance
  final SamService _samService = SamService();


  // Original image reference for long-press preview
  File? _originalImage;
  bool _isShowingOriginal = false;

  // Feature state management for save/cancel workflow
  final FeatureStateCache _featureStateCache = FeatureStateCache();
  File? _savedProcessedImage;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    _originalImage = widget.imageState.selectedImage;
    widget.imageState.addListener(_onImageStateChanged);
    _samService.initialize();
    _applyAgentDefaults();
  }

  @override
  void dispose() {
    _promptController.dispose();
    _maskOverlayImage?.dispose();
    widget.imageState.removeListener(_onImageStateChanged);
    super.dispose();
  }

  void _applyAgentDefaults({bool shouldRebuild = false}) {
    if (!widget.isAgentMode) return;

    void updateState() {
      final params = widget.agentStepParams ?? const <String, dynamic>{};
      
      // Handle mode: scene_text or scene_reference
      final mode = params['mode'] as String?;
      if (mode != null) {
        if (mode == 'scene_text') {
          _inputMode = 'text';
        } else if (mode == 'scene_reference') {
          _inputMode = 'reference';
        }
      } else {
        // Fallback to inputMode if mode not specified
        final inputMode = params['inputMode'] as String?;
        if (inputMode != null && (inputMode == 'text' || inputMode == 'reference')) {
          _inputMode = inputMode;
        }
      }

      // Handle prompt for scene_text mode
      final prompt = params['prompt'] as String?;
      if (prompt != null && prompt.isNotEmpty) {
        _promptController.text = prompt;
      }

      // Handle masking parameter
      final masking = params['masking'] as String?;
      if (masking != null) {
        if (masking == 'none') {
          _maskingEnabled = false;
        } else if (masking == 'object' || masking == 'background') {
          _maskingEnabled = true;
          _applyMode = masking;
      }
      } else {
        // Fallback to individual parameters
      final applyMode = params['applyMode'] as String?;
      if (applyMode == 'object' || applyMode == 'background') {
        _applyMode = applyMode!;
      }

      final maskingEnabled = params['maskingEnabled'] as bool?;
      if (maskingEnabled != null) {
        _maskingEnabled = maskingEnabled;
        }
      }
    }

    if (shouldRebuild && mounted) {
      setState(updateState);
    } else {
      updateState();
    }
  }

  /// Get current parameters for scene feature
  Map<String, dynamic> _getCurrentFeatureParameters() {
    return {
      'inputMode': _inputMode,
      'referenceImage': _referenceImage?.path,
      'prompt': _promptController.text,
      'maskingEnabled': _maskingEnabled,
      'applyMode': _applyMode,
    };
  }

  /// Save current feature state
  void _saveCurrentFeatureState() {
    final currentParams = _getCurrentFeatureParameters();
    final processedImage = widget.imageState.processedImage;

    _featureStateCache.saveState(
      featureName: 'Scene',
      processedImage: processedImage,
      parameters: currentParams,
    );

    if (processedImage != null) {
      _savedProcessedImage = processedImage;
    }

    setState(() {
      _hasUnsavedChanges = false;
    });
  }

  /// Revert to saved state
  void _revertToSavedState() {
    final savedParams = _featureStateCache.loadState('Scene');
    if (savedParams != null) {
      _inputMode = savedParams['inputMode'] ?? _inputMode;
      if (savedParams['referenceImage'] != null) {
        _referenceImage = File(savedParams['referenceImage']);
      }
      _promptController.text = savedParams['prompt'] ?? '';
      _maskingEnabled = savedParams['maskingEnabled'] ?? false;
      _applyMode = savedParams['applyMode'] ?? _applyMode;
    }

    final savedImage = _featureStateCache.getSavedImage();
    if (savedImage != null && savedImage.existsSync()) {
      widget.imageState.setProcessedImage(savedImage);
      _savedProcessedImage = savedImage;
    } else {
      widget.imageState.setProcessedImage(null);
      _savedProcessedImage = null;
    }

    setState(() {
      _hasUnsavedChanges = false;
      if (_currentMask != null && !_maskingEnabled) {
        _currentMask = null;
        _updateMaskOverlay();
      }
    });
  }

  /// Check if there are unsaved changes
  bool _checkForUnsavedChanges() {
    final currentParams = _getCurrentFeatureParameters();
    final hasParamChanges = _featureStateCache.hasUnsavedChanges(
      featureName: 'Scene',
      currentParameters: currentParams,
    );

    final currentProcessedImage = widget.imageState.processedImage;
    final hasImageChanges = currentProcessedImage != _savedProcessedImage;

    return hasParamChanges || hasImageChanges;
  }

  void _onImageStateChanged() {
    if (widget.imageState.selectedImage != _originalImage) {
      setState(() {
        _originalImage = widget.imageState.selectedImage;
        _isShowingOriginal = false;
      });
    }

    if (_currentMask != null &&
        widget.imageState.processedImage == null) {
      setState(() {
        _currentMask = null;
        _maskingEnabled = false;
      });
      _updateMaskOverlay();
    } else if (_currentMask != null) {
      Future.microtask(() {
        if (mounted) {
          _updateMaskOverlay();
        }
      });
    }
  }

  void _onFeatureSave() async {
    _saveCurrentFeatureState();
    
    if (widget.imageState.processedImage != null) {
      widget.imageState.commitProcessedImageAsBase(clearHistory: true);
      _savedProcessedImage = widget.imageState.selectedImage;
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Edit saved and committed!'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
    
    setState(() {
      _hasUnsavedChanges = false;
    });
  }

  Future<void> _saveImageToGallery() async {
    final imageToSave =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;

    if (imageToSave == null) return;

    try {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Watermarking and saving image...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      final result = await ExifSaveService.saveImageWithExif(
        imageFile: imageToSave,
        editState: null, // Scene doesn't have spatial edit state
        applyWatermark: true,
        imageState: widget.imageState,
      );

      if (mounted) {
        if (result['isSuccess'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image saved to gallery!'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['error'] ?? 'Failed to save image'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving image: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _onFeatureCancel() {
    if (widget.imageState.processedImage != null) {
      widget.imageState.setProcessedImage(null);
      setState(() {
        _hasUnsavedChanges = false;
      });
    }
    widget.onBack?.call();
  }

  Future<void> _handleImageTap(Offset localPosition) async {
    if (widget.imageState.selectedImage == null || _isCreatingMask) return;

    final baseImage =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    if (baseImage == null) return;

    final RenderBox? renderBox =
        _imageKey.currentContext?.findRenderObject() as RenderBox?;
    final imageCoords = await getImageCoordinates(
      localPosition,
      renderBox,
      baseImage,
    );
    if (imageCoords == null) return;

    await _createMaskAtPoint(imageCoords.dx, imageCoords.dy);
  }

  Future<void> _createMaskAtPoint(double imageX, double imageY) async {
    final baseImage =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    if (baseImage == null) return;

    setState(() {
      _isCreatingMask = true;
    });

    try {
      await _samService.initSession(baseImage);
      var decodedImage = await decodeImageFile(baseImage);
      if (decodedImage == null) return;

      final originalWidth = decodedImage.width.toDouble();
      final originalHeight = decodedImage.height.toDouble();

      final result = await _samService.segment(
        imageX,
        imageY,
        originalWidth,
        originalHeight,
      );

      final maskBytes = result['mask'] as Uint8List;
      final maskWidth = result['maskWidth'] as int;
      final maskHeight = result['maskHeight'] as int;
      final resultOriginalWidth = result['originalWidth'] as int;
      final resultOriginalHeight = result['originalHeight'] as int;

      final mask = _convertMaskBytesToFullResolution(
        maskBytes,
        maskWidth,
        maskHeight,
        resultOriginalWidth,
        resultOriginalHeight,
      );

      if (mask.length != originalHeight.toInt() ||
          (mask.isNotEmpty && mask[0].length != originalWidth.toInt())) {
        throw Exception('Mask dimensions do not match image dimensions');
      }

      List<List<bool>> finalMask;
      if (_currentMask != null) {
        finalMask = combineMasks(_currentMask!, mask);
      } else {
        finalMask = mask;
      }

      setState(() {
        _currentMask = finalMask;
        _isCreatingMask = false;
      });

      await _updateMaskOverlay();
    } catch (e) {
      print('[Scene] Error creating mask: $e');
      setState(() {
        _isCreatingMask = false;
        _errorMessage = 'Failed to create mask: ${e.toString()}';
      });
    }
  }

  List<List<bool>> _convertMaskBytesToFullResolution(
    Uint8List maskBytes,
    int maskWidth,
    int maskHeight,
    int targetWidth,
    int targetHeight,
  ) {
    if (maskWidth == targetWidth && maskHeight == targetHeight) {
      final mask = List.generate(
        targetHeight,
        (y) => List<bool>.filled(targetWidth, false),
      );

      for (int y = 0; y < targetHeight; y++) {
        for (int x = 0; x < targetWidth; x++) {
          final idx = y * targetWidth + x;
          if (idx < maskBytes.length) {
            mask[y][x] = maskBytes[idx] > 127;
          }
        }
      }

      return mask;
    }

    final maskImage = img.Image(
      width: maskWidth,
      height: maskHeight,
      numChannels: 1,
    );
    for (int i = 0; i < maskBytes.length; i++) {
      final y = i ~/ maskWidth;
      final x = i % maskWidth;
      if (y < maskHeight && x < maskWidth) {
        maskImage.setPixel(
          x,
          y,
          img.ColorRgb8(maskBytes[i], maskBytes[i], maskBytes[i]),
        );
      }
    }

    final resizedMask = img.copyResize(
      maskImage,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.linear,
    );

    final mask = List.generate(
      targetHeight,
      (y) => List<bool>.filled(targetWidth, false),
    );

    for (int y = 0; y < targetHeight; y++) {
      for (int x = 0; x < targetWidth; x++) {
        final pixel = resizedMask.getPixel(x, y);
        mask[y][x] = pixel.r > 127;
      }
    }

    return mask;
  }

  Future<void> _updateMaskOverlay() async {
    final baseImage =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;

    if (_currentMask == null || baseImage == null) {
      _maskOverlayImage?.dispose();
      _maskOverlayImage = null;
      if (mounted) setState(() {});
      return;
    }

    try {
      final originalImage = await decodeImageFile(baseImage);
      if (originalImage == null) return;

      final mask = _currentMask!;
      final width = originalImage.width;
      final height = originalImage.height;

      final overlay = img.Image(width: width, height: height, numChannels: 4);

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          if (y < mask.length && x < mask[y].length && mask[y][x]) {
            overlay.setPixel(x, y, img.ColorRgba8(255, 0, 0, 200));
          } else {
            overlay.setPixel(x, y, img.ColorRgba8(0, 0, 0, 0));
          }
        }
      }

      final overlayBytes = img.encodePng(overlay);
      final codec = await ui.instantiateImageCodec(overlayBytes);
      final frame = await codec.getNextFrame();
      _maskOverlayImage?.dispose();
      _maskOverlayImage = frame.image;

      if (mounted) setState(() {});
    } catch (e) {
      // Error updating mask overlay - silently fail
    }
  }

  Future<void> _handleSceneTransfer() async {
    // Prevent concurrent execution
    if (_isProcessingSceneTransfer) {
      print('[SceneScreen] Skipping concurrent scene transfer call');
      return;
    }

    if (widget.imageState.selectedImage == null) {
      setState(() {
        _errorMessage = 'Please select an image first';
      });
      return;
    }

    // Acquire lock
    _isProcessingSceneTransfer = true;

    String prompt;

    if (_inputMode == 'text') {
      prompt = _promptController.text.trim();
      if (prompt.isEmpty) {
        setState(() {
          _errorMessage = 'Please enter a prompt';
        });
        return;
      }
    } else {
      if (_referenceImage == null) {
        setState(() {
          _errorMessage = 'Please select a reference image';
        });
        return;
      }

      setState(() {
        _isProcessing = true;
        _errorMessage = null;
      });

      try {
        final textExtractorService = TextExtractorService();
        prompt = await textExtractorService.extractAmbienceCaption(
          _referenceImage!,
        );
      } catch (e) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Failed to extract prompt from reference image: ${e.toString().replaceFirst('Exception: ', '')}';
        });
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final cosxlService = CosXLService();
      final baseImage =
          widget.imageState.processedImage ?? widget.imageState.selectedImage;
      if (baseImage == null) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Please select an image first';
        });
        return;
      }
      File imageToSend = baseImage;
      List<List<bool>>? maskToSend = _currentMask;

      if (_currentMask != null && _applyMode == 'background') {
        maskToSend = invertMask(_currentMask!);
      }

      final resultFile = await cosxlService.transferScene(
        imageToSend,
        prompt,
        mask: maskToSend,
      );

      File finalResultFile = resultFile;

      if (_currentMask != null) {
        finalResultFile = await _overlayResultOnOriginal(
          resultFile,
          isBackgroundMode: _applyMode == 'background',
        );
      }

      widget.imageState.setProcessedImage(finalResultFile);

      setState(() {
        _isProcessing = false;
        _currentMask = null;
        _maskingEnabled = false;
        _hasUnsavedChanges = _checkForUnsavedChanges();
      });
      await _updateMaskOverlay();
    } catch (e) {
      setState(() {
        _isProcessing = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
      print('[SceneScreen] Error in _handleSceneTransfer: $e');
    } finally {
      // Always release lock
      _isProcessingSceneTransfer = false;
    }
  }

  Future<File> _overlayResultOnOriginal(
    File apiResultFile, {
    bool isBackgroundMode = false,
  }) async {
    final baseImage =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    if (baseImage == null || _currentMask == null) {
      return apiResultFile;
    }

    try {
      final originalImage = await decodeImageFile(baseImage);
      if (originalImage == null) {
        throw Exception('Failed to decode original image');
      }

      final resultImage = await decodeImageFile(apiResultFile);
      if (resultImage == null) {
        throw Exception('Failed to decode API result image');
      }

      final mask = _currentMask!;
      final width = originalImage.width;
      final height = originalImage.height;

      List<List<bool>> processedMask = mask;
      if (mask.length != height ||
          (mask.isNotEmpty && mask[0].length != width)) {
        processedMask = resizeMask(
          mask,
          mask.length,
          mask.isNotEmpty ? mask[0].length : 0,
          height,
          width,
        );
      }

      img.Image resizedResult = resultImage;
      if (resultImage.width != width || resultImage.height != height) {
        resizedResult = img.copyResize(
          resultImage,
          width: width,
          height: height,
          interpolation: img.Interpolation.linear,
        );
      }

      final composite = img.copyResize(
        originalImage,
        width: width,
        height: height,
      );

      final List<List<bool>> replaceMask;
      if (isBackgroundMode) {
        replaceMask = invertMask(processedMask);
      } else {
        replaceMask = processedMask;
      }

      if (isBackgroundMode) {
        const int featherRadius = 2;
        final blendMask = List.generate(
          height,
          (_) => List<double>.filled(width, 0.0),
        );

        for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
            if (y < replaceMask.length &&
                x < replaceMask[y].length &&
                replaceMask[y][x]) {
              double minDistToEdge = double.infinity;
              for (int dy = -featherRadius; dy <= featherRadius; dy++) {
                for (int dx = -featherRadius; dx <= featherRadius; dx++) {
                  final nx = x + dx;
                  final ny = y + dy;
                  if (ny >= 0 &&
                      ny < replaceMask.length &&
                      nx >= 0 &&
                      nx < replaceMask[ny].length) {
                    if (!replaceMask[ny][nx]) {
                      final dist = (dx * dx + dy * dy).toDouble();
                      if (dist < minDistToEdge) minDistToEdge = dist;
                    }
                  }
                }
              }
              if (minDistToEdge < featherRadius * featherRadius) {
                blendMask[y][x] =
                    (minDistToEdge / (featherRadius * featherRadius)).clamp(
                  0.0,
                  1.0,
                );
              } else {
                blendMask[y][x] = 1.0;
              }
            } else {
              blendMask[y][x] = 0.0;
            }
          }
        }

        for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
            final blendFactor = blendMask[y][x];
            if (blendFactor > 0.0) {
              final originalPixel = composite.getPixel(x, y);
              final resultPixel = resizedResult.getPixel(x, y);

              final rVal =
                  (originalPixel.r * (1.0 - blendFactor)) +
                  (resultPixel.r * blendFactor);
              final gVal =
                  (originalPixel.g * (1.0 - blendFactor)) +
                  (resultPixel.g * blendFactor);
              final bVal =
                  (originalPixel.b * (1.0 - blendFactor)) +
                  (resultPixel.b * blendFactor);

              final rInt = rVal.clamp(0.0, 255.0).round();
              final gInt = gVal.clamp(0.0, 255.0).round();
              final bInt = bVal.clamp(0.0, 255.0).round();
              final aInt = originalPixel.a.toInt();

              composite.setPixel(x, y, img.ColorRgba8(rInt, gInt, bInt, aInt));
            }
          }
        }
      } else {
        for (int y = 0; y < height; y++) {
          for (int x = 0; x < width; x++) {
            if (y < replaceMask.length &&
                x < replaceMask[y].length &&
                replaceMask[y][x]) {
              final resultPixel = resizedResult.getPixel(x, y);
              composite.setPixel(x, y, resultPixel);
            }
          }
        }
      }

      final compositeBytes = img.encodePng(composite);
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final compositeFile = File('${tempDir.path}/composite_$timestamp.png');
      await compositeFile.writeAsBytes(compositeBytes);

      return compositeFile;
    } catch (e) {
      print('[Scene] Error overlaying result: $e');
      return apiResultFile;
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseImageForOverlay =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    Widget? maskOverlay;
    // Hide mask overlay during processing to show loading animation
    if (_currentMask != null &&
        _maskOverlayImage != null &&
        baseImageForOverlay != null &&
        !_isShowingOriginal &&
        !_isProcessing &&
        !_isCreatingMask) {
      maskOverlay = ListenableBuilder(
        listenable: widget.imageState,
        builder: (context, _) {
          if (_maskOverlayImage == null || _currentMask == null) {
            return const SizedBox.shrink();
          }
          final baseImageForPainter =
              widget.imageState.processedImage ??
              widget.imageState.selectedImage;
          if (baseImageForPainter == null) {
            return const SizedBox.shrink();
          }
          return Positioned.fill(
            child: CustomPaint(
              painter: MaskPainter(_maskOverlayImage!, baseImageForPainter),
            ),
          );
        },
      );
    }

    return EditorGradientBackground(
      child: SafeArea(
        child: Column(
        children: [
          // Editor header with back, undo, redo, save (shown in both modes)
          EditorHeader(
            imageState: widget.imageState,
            onBack: widget.onBack,
            onSave: _onFeatureSave,
            onSaveToGallery: _saveImageToGallery,
            isSaveEnabled: true,
            isAgentMode: widget.isAgentMode,
            onExitAgentMode: widget.onExitAgentMode,
            onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
          ),
          // Agent plan stepper below the header (only in agent mode after planning)
          if (widget.isAgentMode)
            const AgentPlanStepper(padding: EdgeInsets.fromLTRB(16, 0, 16, 8)),
          ImageCanvas(
            imageState: widget.imageState,
            originalImage: _originalImage,
            savedImage: _savedProcessedImage,
            isShowingOriginal: _isShowingOriginal,
            isProcessing: _isProcessing,
            isCreatingMask: _isCreatingMask,
            onLongPressStart: _maskingEnabled &&
                    !_isProcessing &&
                    !_isCreatingMask
                ? null
                : () {
                    if (_originalImage != null) {
                      setState(() {
                        _isShowingOriginal = true;
                      });
                    }
                  },
            onLongPressEnd: _maskingEnabled &&
                    !_isProcessing &&
                    !_isCreatingMask
                ? null
                : () {
                    setState(() {
                      _isShowingOriginal = false;
                    });
                  },
            onTapDown: _maskingEnabled &&
                    !_isProcessing &&
                    !_isCreatingMask &&
                    widget.imageState.selectedImage != null
                ? (details) => _handleImageTap(details.localPosition)
                : null,
            overlay: maskOverlay,
            imageKey: _imageKey,
          ),
          // Instruction text when tap mode is enabled
          if (_maskingEnabled &&
              _inputMode == 'text' &&
              !_isProcessing &&
              !_isCreatingMask &&
              widget.imageState.selectedImage != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'click on the image to draw mask',
                style: TextStyle(
                  color: Theme.of(context).extension<AppColors>()!.muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  decoration: TextDecoration.none,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          SceneModeUI(
            imageState: widget.imageState,
            inputMode: _inputMode,
            promptController: _promptController,
            referenceImage: _referenceImage,
            isProcessing: _isProcessing,
            errorMessage: _errorMessage,
            maskingEnabled: _maskingEnabled,
            currentMask: _currentMask,
            applyMode: _applyMode,
            onInputModeChanged: (mode) {
              setState(() {
                _inputMode = mode;
                _hasUnsavedChanges = _checkForUnsavedChanges();
              });
            },
            onReferenceImageChanged: (image) {
              setState(() {
                _referenceImage = image;
              });
            },
            onErrorDismiss: () {
              setState(() {
                _errorMessage = null;
              });
            },
            onMaskingEnabledChanged: (enabled) {
              setState(() {
                _maskingEnabled = enabled;
                if (!enabled) {
                  _currentMask = null;
                  _updateMaskOverlay();
                }
                _hasUnsavedChanges = _checkForUnsavedChanges();
              });
            },
            onMaskCleared: () {
              setState(() {
                _currentMask = null;
              });
              _updateMaskOverlay();
            },
            onApplyModeChanged: (mode) {
              setState(() {
                _applyMode = mode;
                _hasUnsavedChanges = _checkForUnsavedChanges();
              });
            },
            onTransfer: _handleSceneTransfer,
          ),
          // Feature Action Bar (shown when not in agent mode)
          if (!widget.isAgentMode)
            FeatureActionBar(
              featureName: 'Scene',
              onSave: _onFeatureSave,
              onCancel: _onFeatureCancel,
              hasUnsavedChanges: _hasUnsavedChanges,
              isSaveEnabled: true,
            ),
          // Agent bottom navigation (back/next arrows) - only in agent mode
          if (widget.isAgentMode)
            AgentBottomNav(
              onNext: widget.onAgentNext,
              onBack: widget.onAgentPrevious,
              isBusy: _isProcessing,
            ),
        ],
      ),
      ),
    );
  }
}

