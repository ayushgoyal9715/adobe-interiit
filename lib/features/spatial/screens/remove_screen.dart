// Remove Screen
// - Top header with undo/redo buttons, "Remove" title, and menu button
// - Large canvas/preview area for image and mask overlay
// - Mode selector (Mask/Draw) and controls (Clear/Remove buttons)
// - FeatureActionBar for save/cancel at bottom

import 'dart:async';
import 'dart:isolate';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'dart:io';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/headers/editor_header.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/widgets/image_display.dart';
import '../../../core/widgets/loading_overlay.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../../../core/widgets/ripple_effect.dart';
import '../../../core/widgets/liquid_glass_widget.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import '../../../core/models/image_state.dart';
import '../../../core/services/sam_service.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/mask_utils.dart';
import '../../../core/utils/coordinate_utils.dart';
import '../../../core/isolates/isolate_communication.dart';
import '../../../core/utils/progress_tracker.dart';
import '../../../services/remove_direct_service.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../agent/widgets/agent_plan_stepper.dart';

enum RemoveSubMode { draw, mask }

class RemoveScreen extends StatefulWidget {
  final NavTab selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onBack;
  final ImageState imageState;
  final bool isAgentMode;
  final Map<String, dynamic>? agentStepParams;
  final String? agentToolId;
  final VoidCallback? onAgentNext;
  final VoidCallback? onAgentSkip;
  final VoidCallback? onAgentPrevious;
  final VoidCallback? onExitAgentMode;
  final VoidCallback? onExitAgentModeWithReset;

  const RemoveScreen({
    super.key,
    required this.selectedTab,
    required this.imageState,
    this.onTabTap,
    this.onSearchTap,
    this.onBack,
    this.isAgentMode = false,
    this.agentStepParams,
    this.agentToolId,
    this.onAgentNext,
    this.onAgentSkip,
    this.onAgentPrevious,
    this.onExitAgentMode,
    this.onExitAgentModeWithReset,
  });

  @override
  State<RemoveScreen> createState() => _RemoveScreenState();
}

class _RemoveScreenState extends State<RemoveScreen> {
  RemoveSubMode _removeSubMode = RemoveSubMode.mask;
  List<List<bool>> _removeMask = [];
  List<Offset> _removeTapPoints = [];
  List<List<List<bool>>> _removeMaskSegments = [];
  ui.Image? _displayImage;
  ui.Image? _maskOverlayImage;
  ui.Image? _resultDisplayImage;
  bool _isRemoving = false;
  bool _isProcessing = false;

  // Custom painter state
  final List<Path> _drawingPaths = [];
  Path? _currentPath;
  final GlobalKey _dragDropImageKey = GlobalKey();

  // Services
  final RemoveDirectService _removeService = RemoveDirectService();
  final SamService _samService = SamService();

  // Progress tracking
  ProgressTracker? _progressTracker;

  // Base mask dilation amount for auto detect mode (in pixels)
  static const int _baseMaskDilationPixels = 3;

  // Feature state management
  File? _savedProcessedImage;
  bool _hasUnsavedChanges = false;

  // Ripple effect state
  Offset? _ripplePosition;
  bool _showRipple = false;

  @override
  void initState() {
    super.initState();
    // Load display image if available
    if (widget.imageState.selectedImage != null) {
      _loadDisplayImage();
      _initializeSAMSession();
    }
    // Listen for image state changes
    widget.imageState.addListener(_onImageStateChanged);
    _applyAgentDefaults();
  }

  @override
  void dispose() {
    widget.imageState.removeListener(_onImageStateChanged);
    _displayImage?.dispose();
    _maskOverlayImage?.dispose();
    _resultDisplayImage?.dispose();
    super.dispose();
  }

  void _onImageStateChanged() {
    if (widget.imageState.selectedImage != null) {
      _loadDisplayImage();
      _initializeSAMSession();
    }
    // Update unsaved changes flag
    setState(() {
      _hasUnsavedChanges = _checkForUnsavedChanges();
    });
  }

  Future<void> _initializeSAMSession() async {
    if (widget.imageState.selectedImage == null) return;
    try {
      await _samService.initSession(widget.imageState.selectedImage!);
    } catch (e) {
      print('[RemoveScreen] Error initializing SAM session: $e');
    }
  }

  void _applyAgentDefaults({bool shouldRebuild = false}) {
    if (!widget.isAgentMode) return;

    void updateState() {
      final params = widget.agentStepParams ?? const <String, dynamic>{};
      if (widget.agentToolId == 'remove') {
        final subMode = (params['subMode'] as String?)?.toLowerCase();
        if (subMode == 'draw') {
          _removeSubMode = RemoveSubMode.draw;
        } else {
          _removeSubMode = RemoveSubMode.mask;
        }
      }
    }

    if (shouldRebuild && mounted) {
      setState(updateState);
    } else {
      updateState();
    }
  }

  Future<void> _loadDisplayImage() async {
    if (widget.imageState.selectedImage == null) return;

    final decodedImage = await decodeImageFile(
      widget.imageState.selectedImage!,
    );
    if (decodedImage == null || !mounted) return;

    img.Image processedImage = decodedImage;
    const maxDisplaySize = 1920;
    if (processedImage.width > maxDisplaySize ||
        processedImage.height > maxDisplaySize) {
      final scale =
          maxDisplaySize /
          (processedImage.width > processedImage.height
              ? processedImage.width
              : processedImage.height);
      processedImage = img.copyResize(
        processedImage,
        width: (processedImage.width * scale).round(),
        height: (processedImage.height * scale).round(),
        interpolation: img.Interpolation.linear,
      );
    }

    final uiImage = await _imageToUiImage(processedImage);
    if (mounted) {
      setState(() {
        _displayImage?.dispose();
        _displayImage = uiImage;
      });
    }
  }

  Future<ui.Image> _imageToUiImage(img.Image image) async {
    final pngBytes = img.encodePng(image);
    final codec = await ui.instantiateImageCodec(pngBytes);
    final frame = await codec.getNextFrame();
    return frame.image;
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

  int _calculateAdaptiveDilation(List<List<bool>> mask) {
    if (mask.isEmpty || mask[0].isEmpty) return _baseMaskDilationPixels;

    int area = 0;
    int minX = mask[0].length;
    int maxX = 0;
    int minY = mask.length;
    int maxY = 0;

    for (int y = 0; y < mask.length; y++) {
      for (int x = 0; x < mask[y].length; x++) {
        if (mask[y][x]) {
          area++;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }

    if (area == 0) return _baseMaskDilationPixels;

    final width = maxX - minX + 1;
    final height = maxY - minY + 1;
    final diagonal = (width * width + height * height) / (width + height);

    int dilation;
    if (area < 500) {
      dilation = _baseMaskDilationPixels;
    } else if (area < 5000) {
      final ratio = (area - 500) / 4500.0;
      dilation = (_baseMaskDilationPixels + (ratio * 3)).round();
    } else {
      final ratio = ((area - 5000) / 20000.0).clamp(0.0, 1.0);
      dilation = (6 + (ratio * 4)).round();
    }

    if (diagonal > 200) {
      dilation = (dilation * 1.2).round();
    }

    return dilation.clamp(3, 12);
  }

  Future<void> _onImageTapForMask(Offset localPosition) async {
    if (widget.imageState.selectedImage == null || _isProcessing) return;

    // Show ripple effect at tap position
    setState(() {
      _ripplePosition = localPosition;
      _showRipple = true;
    });

    // Hide ripple after animation completes
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() {
          _showRipple = false;
        });
      }
    });

    final RenderBox? renderBox =
        _dragDropImageKey.currentContext?.findRenderObject() as RenderBox?;
    final imageCoords = await getImageCoordinates(
      localPosition,
      renderBox,
      widget.imageState.selectedImage!,
    );
    if (imageCoords == null) return;

    _progressTracker = ProgressTracker(stages: ProgressStages.samSegmentation);
    _progressTracker!.start();

    setState(() {
      _isProcessing = true;
    });

    try {
      await _samService.initSession(widget.imageState.selectedImage!);

      var decodedImage = await decodeImageFile(
        widget.imageState.selectedImage!,
      );
      if (decodedImage == null) return;

      img.Image processedImage = decodedImage;
      const maxDisplaySize = 1920;
      if (processedImage.width > maxDisplaySize ||
          processedImage.height > maxDisplaySize) {
        final scale =
            maxDisplaySize /
            (processedImage.width > processedImage.height
                ? processedImage.width
                : processedImage.height);
        processedImage = img.copyResize(
          processedImage,
          width: (processedImage.width * scale).round(),
          height: (processedImage.height * scale).round(),
          interpolation: img.Interpolation.linear,
        );
      }

      final tempBytes = img.encodePng(processedImage);
      final tempFile = File(
        '${widget.imageState.selectedImage!.parent.path}/temp_sam_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await tempFile.writeAsBytes(tempBytes);

      final progressReceivePort = ReceivePort();
      final progressPort = progressReceivePort.sendPort;
      StreamSubscription? progressSub;
      progressSub = progressReceivePort.listen((progressData) {
        if (progressData is Map<String, dynamic>) {
          final progressMsg = ProgressMessage.fromJson(progressData);
          _progressTracker?.updateStage(
            progressMsg.stage,
            progressMsg.progress,
            message: progressMsg.message,
          );
        }
      });

      final result = await _samService.segment(
        imageCoords.dx,
        imageCoords.dy,
        decodedImage.width.toDouble(),
        decodedImage.height.toDouble(),
        progressPort: progressPort,
      );

      await progressSub.cancel();
      progressReceivePort.close();
      _progressTracker?.complete();

      final maskBytes = result['mask'] as Uint8List;
      final maskWidth = result['maskWidth'] as int;
      final maskHeight = result['maskHeight'] as int;
      final originalWidth = result['originalWidth'] as int;
      final originalHeight = result['originalHeight'] as int;

      final mask = _convertMaskBytesToFullResolution(
        maskBytes,
        maskWidth,
        maskHeight,
        originalWidth,
        originalHeight,
      );

      final adaptiveDilationPixels = _calculateAdaptiveDilation(mask);
      final dilatedMask = dilateMask(mask, adaptiveDilationPixels);

      setState(() {
        _removeTapPoints.add(imageCoords);
        _removeMaskSegments.add(dilatedMask);

        if (_removeMaskSegments.length == 1) {
          _removeMask = dilatedMask;
        } else {
          _removeMask = combineMasks(_removeMask, dilatedMask);
        }
      });
      await _updateMaskOverlay();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error generating mask: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _removeObject() async {
    if (widget.imageState.selectedImage == null || _removeMask.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an image and create a mask first'),
        ),
      );
      return;
    }

    setState(() {
      _isRemoving = true;
    });

    try {
      final resultFile = await _removeService.removeDirectWithMask(
        imageFile: widget.imageState.selectedImage!,
        mask: _removeMask,
      );

      final decodedResult = await decodeImageFile(resultFile);
      if (decodedResult != null) {
        img.Image processedResult = decodedResult;
        const maxDisplaySize = 1920;
        if (processedResult.width > maxDisplaySize ||
            processedResult.height > maxDisplaySize) {
          final scale =
              maxDisplaySize /
              (processedResult.width > processedResult.height
                  ? processedResult.width
                  : processedResult.height);
          processedResult = img.copyResize(
            processedResult,
            width: (processedResult.width * scale).round(),
            height: (processedResult.height * scale).round(),
            interpolation: img.Interpolation.linear,
          );
        }

        final uiResultImage = await _imageToUiImage(processedResult);
        if (mounted) {
          setState(() {
            _resultDisplayImage?.dispose();
            _resultDisplayImage = uiResultImage;
            _maskOverlayImage?.dispose();
            _maskOverlayImage = null;
            widget.imageState.setProcessedImage(resultFile);
            _hasUnsavedChanges = _checkForUnsavedChanges();
          });
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Object removed successfully!')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error removing object: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isRemoving = false;
        });
      }
    }
  }

  void _clearMask() {
    setState(() {
      _removeMask = [];
      _removeTapPoints.clear();
      _removeMaskSegments.clear();
      _drawingPaths.clear();
      _currentPath = null;
    });
    _updateMaskOverlay();
  }

  void _onDrawingStart(Offset localPosition) {
    setState(() {
      _currentPath = Path()..moveTo(localPosition.dx, localPosition.dy);
    });
  }

  void _onDrawingUpdate(Offset localPosition) {
    setState(() {
      _currentPath?.lineTo(localPosition.dx, localPosition.dy);
    });
  }

  void _onDrawingEnd() async {
    if (_currentPath != null) {
      _currentPath!.close();
      setState(() {
        _drawingPaths.add(_currentPath!);
        _currentPath = null;
      });
      await _convertPathsToMask();
    }
  }

  Future<void> _convertPathsToMask() async {
    if (widget.imageState.selectedImage == null || _drawingPaths.isEmpty) {
      return;
    }

    try {
      var decodedImage = await decodeImageFile(
        widget.imageState.selectedImage!,
      );
      if (decodedImage == null) return;

      final imageWidth = decodedImage.width;
      final imageHeight = decodedImage.height;

      final RenderBox? renderBox =
          _dragDropImageKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null) return;

      final displaySize = renderBox.size;

      final imageAspectRatio = imageWidth / imageHeight;
      final displayAspectRatio = displaySize.width / displaySize.height;

      double displayedWidth, displayedHeight, offsetX, offsetY;

      if (imageAspectRatio > displayAspectRatio) {
        displayedWidth = displaySize.width;
        displayedHeight = displaySize.width / imageAspectRatio;
        offsetX = 0;
        offsetY = (displaySize.height - displayedHeight) / 2;
      } else {
        displayedHeight = displaySize.height;
        displayedWidth = displaySize.height * imageAspectRatio;
        offsetX = (displaySize.width - displayedWidth) / 2;
        offsetY = 0;
      }

      final mask = List.generate(
        imageHeight,
        (_) => List<bool>.filled(imageWidth, false),
      );

      final combinedPath = Path();
      for (final path in _drawingPaths) {
        combinedPath.addPath(path, Offset.zero);
      }

      if (_drawingPaths.isEmpty) return;

      final bounds = combinedPath.getBounds();
      final minX = bounds.left.clamp(0.0, displayedWidth);
      final maxX = bounds.right.clamp(0.0, displayedWidth);
      final minY = bounds.top.clamp(0.0, displayedHeight);
      final maxY = bounds.bottom.clamp(0.0, displayedHeight);

      for (int py = minY.round(); py < maxY.round(); py++) {
        for (int px = minX.round(); px < maxX.round(); px++) {
          final point = Offset(px.toDouble(), py.toDouble());

          bool isInside = false;
          for (final path in _drawingPaths) {
            if (path.contains(point)) {
              isInside = true;
              break;
            }
          }

          if (isInside) {
            final imageX = ((px - offsetX) / displayedWidth * imageWidth)
                .round();
            final imageY = ((py - offsetY) / displayedHeight * imageHeight)
                .round();

            if (imageX >= 0 &&
                imageX < imageWidth &&
                imageY >= 0 &&
                imageY < imageHeight) {
              mask[imageY][imageX] = true;
            }
          }
        }
      }

      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white;

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawPath(combinedPath, strokePaint);
      final picture = recorder.endRecording();
      final strokeImage = await picture.toImage(
        displayedWidth.round(),
        displayedHeight.round(),
      );
      final strokeByteData = await strokeImage.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (strokeByteData != null) {
        final strokePixels = strokeByteData.buffer.asUint8List();
        for (int py = 0; py < displayedHeight.round(); py++) {
          for (int px = 0; px < displayedWidth.round(); px++) {
            final pixelIndex = (py * displayedWidth.round() + px) * 4;
            final alpha = strokePixels[pixelIndex + 3];

            if (alpha > 128) {
              final imageX = ((px - offsetX) / displayedWidth * imageWidth)
                  .round();
              final imageY = ((py - offsetY) / displayedHeight * imageHeight)
                  .round();

              if (imageX >= 0 &&
                  imageX < imageWidth &&
                  imageY >= 0 &&
                  imageY < imageHeight) {
                mask[imageY][imageX] = true;
              }
            }
          }
        }
      }

      final dilatedMask = dilateMask(mask, 3);

      setState(() {
        _removeMask = dilatedMask;
      });

      await _updateMaskOverlay();
    } catch (e) {
      print('[Remove] Error converting paths to mask: $e');
    }
  }

  Future<void> _updateMaskOverlay() async {
    if (widget.imageState.selectedImage == null || _removeMask.isEmpty) {
      setState(() {
        _maskOverlayImage?.dispose();
        _maskOverlayImage = null;
      });
      return;
    }

    var decodedImage = await decodeImageFile(widget.imageState.selectedImage!);
    if (decodedImage == null) return;

    img.Image processedImage = decodedImage;
    const maxDisplaySize = 1920;
    if (processedImage.width > maxDisplaySize ||
        processedImage.height > maxDisplaySize) {
      final scale =
          maxDisplaySize /
          (processedImage.width > processedImage.height
              ? processedImage.width
              : processedImage.height);
      processedImage = img.copyResize(
        processedImage,
        width: (processedImage.width * scale).round(),
        height: (processedImage.height * scale).round(),
        interpolation: img.Interpolation.linear,
      );
    }

    final imageWidth = processedImage.width;
    final imageHeight = processedImage.height;

    List<List<bool>> processedMask = _removeMask;
    if (_removeMask.length != imageHeight ||
        (_removeMask.isNotEmpty && _removeMask[0].length != imageWidth)) {
      processedMask = resizeMask(
        _removeMask,
        _removeMask.length,
        _removeMask.isNotEmpty ? _removeMask[0].length : 0,
        imageHeight,
        imageWidth,
      );
    }

    final overlay = img.Image(width: imageWidth, height: imageHeight);
    for (int y = 0; y < imageHeight; y++) {
      for (int x = 0; x < imageWidth; x++) {
        final originalPixel = processedImage.getPixel(x, y);
        if (y < processedMask.length &&
            x < processedMask[y].length &&
            processedMask[y][x]) {
          overlay.setPixel(
            x,
            y,
            img.ColorRgba8(
              ((originalPixel.r * 0.5 + 255 * 0.5).clamp(0, 255).toInt()),
              ((originalPixel.g * 0.5).clamp(0, 255).toInt()),
              ((originalPixel.b * 0.5).clamp(0, 255).toInt()),
              255,
            ),
          );
        } else {
          overlay.setPixel(x, y, originalPixel);
        }
      }
    }

    final uiImage = await _imageToUiImage(overlay);
    if (mounted) {
      setState(() {
        _maskOverlayImage?.dispose();
        _maskOverlayImage = uiImage;
      });
    }
  }

  String _getRemoveInstructionText() {
    if (_removeMask.isEmpty) {
      return _removeSubMode == RemoveSubMode.mask
          ? 'Tap on objects to add to mask, then tap Remove'
          : 'Draw over the object to select it, then tap Remove';
    } else {
      return _removeSubMode == RemoveSubMode.mask
          ? 'Tap to add more, or tap Remove to remove objects'
          : 'Continue drawing or tap Remove to remove the object';
    }
  }

  bool _checkForUnsavedChanges() {
    final currentProcessedImage = widget.imageState.processedImage;
    final hasImageChanges = currentProcessedImage != _savedProcessedImage;
    return hasImageChanges;
  }

  void _onFeatureSave() async {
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
        editState: null, // Remove doesn't have spatial edit state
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
    }
    _clearMask();
    setState(() {
      _hasUnsavedChanges = false;
    });
    widget.onBack?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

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
              isSaveEnabled: _hasUnsavedChanges,
              isAgentMode: widget.isAgentMode,
              onExitAgentMode: widget.onExitAgentMode,
              onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
            ),
            // Agent plan stepper below the header (only in agent mode after planning)
            if (widget.isAgentMode)
              const AgentPlanStepper(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
              ),
            Expanded(
              child: Center(
                child: Hero(
                  tag: 'editor_image_hero',
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    child: _buildRemoveImageDisplay(context, colors),
                  ),
                ),
              ),
            ),
            _buildRemoveControls(context, colors),
            FeatureActionBar(
              featureName: 'Remove',
              onSave: _onFeatureSave,
              onCancel: _onFeatureCancel,
              hasUnsavedChanges: _hasUnsavedChanges,
              isSaveEnabled: true,
            ),
            if (widget.isAgentMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: AgentBottomNav(
                  onNext: widget.onAgentNext,
                  onBack: widget.onAgentPrevious,
                  isBusy: _isProcessing || _isRemoving,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoveImageDisplay(BuildContext context, AppColors colors) {
    return GestureDetector(
      key: _dragDropImageKey,
      onTapDown:
          !_isProcessing && !_isRemoving && _removeSubMode == RemoveSubMode.mask
          ? (details) => _onImageTapForMask(details.localPosition)
          : null,
      onPanStart:
          !_isProcessing && !_isRemoving && _removeSubMode == RemoveSubMode.draw
          ? (details) => _onDrawingStart(details.localPosition)
          : null,
      onPanUpdate:
          !_isProcessing && !_isRemoving && _removeSubMode == RemoveSubMode.draw
          ? (details) => _onDrawingUpdate(details.localPosition)
          : null,
      onPanEnd:
          !_isProcessing && !_isRemoving && _removeSubMode == RemoveSubMode.draw
          ? (details) => _onDrawingEnd()
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: double.infinity),
          child: _isProcessing || _isRemoving
              ? LoadingOverlay(
                  isVisible: true,
                  tracker: _progressTracker,
                  backgroundColor: Colors.grey[300],
                  opacity: 1.0,
                  showOnlyAnimation: true,
                )
              : Stack(
                  children: [
                    _resultDisplayImage != null
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              return CustomPaint(
                                size: Size(
                                  constraints.maxWidth,
                                  constraints.maxHeight,
                                ),
                                painter: _ImagePainter(_resultDisplayImage!),
                              );
                            },
                          )
                        : widget.imageState.processedImage != null
                        ? ImageDisplay(
                            imageFile: widget.imageState.processedImage!,
                            fit: BoxFit.contain,
                          )
                        : _maskOverlayImage != null
                        ? LayoutBuilder(
                            builder: (context, constraints) {
                              return CustomPaint(
                                size: Size(
                                  constraints.maxWidth,
                                  constraints.maxHeight,
                                ),
                                painter: _ImagePainter(_maskOverlayImage!),
                              );
                            },
                          )
                        : _displayImage != null
                        ? CustomPaint(
                            size: Size.infinite,
                            painter: _DrawingImagePainter(
                              _displayImage!,
                              _drawingPaths,
                              _currentPath,
                              widget.imageState.selectedImage!,
                            ),
                          )
                        : widget.imageState.selectedImage != null
                        ? ImageDisplay(
                            imageFile: widget.imageState.selectedImage!,
                            fit: BoxFit.contain,
                          )
                        : const Center(
                            child: LottieLoadingWidget(width: 80, height: 80),
                          ),
                    if (_resultDisplayImage == null)
                      Positioned(
                        bottom: 16,
                        left: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _getRemoveInstructionText(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              decoration: TextDecoration.none,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    // Ripple effect overlay
                    if (_showRipple && _ripplePosition != null)
                      RippleEffect(
                        position: _ripplePosition!,
                        color: Colors.white,
                        maxRadius: 40.0,
                        duration: const Duration(milliseconds: 600),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildRemoveControls(BuildContext context, AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Object Selection section
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Object Selection',
                style: TextStyle(
                  color: const ui.Color.fromARGB(
                    255,
                    225,
                    223,
                    223,
                  ), // Muted grey text
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  decoration: TextDecoration.none,
                ),
              ),
              const Spacer(),
              _buildCircularModeButton(
                context,
                RemoveSubMode.mask,
                Icons.near_me_outlined, // Cursor icon
                colors,
              ),
              const SizedBox(width: 16), // Spacing between buttons
              _buildCircularModeButton(
                context,
                RemoveSubMode.draw,
                Icons.brush_outlined, // Brush icon
                colors,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSmallButton(
                context,
                onPressed:
                    widget.imageState.selectedImage == null ||
                        _isProcessing ||
                        _isRemoving
                    ? null
                    : _clearMask,
                label: 'Clear',
                colors: colors,
              ),
              _buildSmallButton(
                context,
                onPressed:
                    _removeMask.isEmpty ||
                        widget.imageState.selectedImage == null ||
                        _isProcessing ||
                        _isRemoving
                    ? null
                    : _removeObject,
                label: 'Remove',
                colors: colors,
                isPrimary: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCircularModeButton(
    BuildContext context,
    RemoveSubMode mode,
    IconData icon,
    AppColors colors,
  ) {
    final isSelected = _removeSubMode == mode;

    return GestureDetector(
      onTap: () {
        setState(() {
          _removeSubMode = mode;
          _removeMask = [];
          _removeTapPoints.clear();
          _removeMaskSegments.clear();
          _drawingPaths.clear();
          _currentPath = null;
        });
        _updateMaskOverlay();
      },
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            // Bright white blur shadow behind the button - very very low intensity
            BoxShadow(
              color: isSelected
                  ? Colors.white.withOpacity(0.08) // Very very low intensity
                  : Colors.white.withOpacity(0.05), // Very very low intensity
              offset: const Offset(0, 0),
              blurRadius: 12,
              spreadRadius: 2,
            ),
            // Dark shadow for depth - very very low intensity
            BoxShadow(
              color: Colors.black.withOpacity(0.15), // Very very low intensity
              offset: const Offset(2, 2),
              blurRadius: 4,
            ),
          ],
        ),
        child: Stack(
          children: [
            // Liquid glass base
            LiquidGlassWidget(
              variant: isSelected
                  ? LiquidGlassVariant.activePill
                  : LiquidGlassVariant.standard,
              customBorderRadius: 100, // Fully circular
              width: 42,
              height: 42,
              glowColor: isSelected
                  ? const ui.Color.fromARGB(80, 100, 80, 120)
                  : null, // Darker glow
              customSettings: isSelected
                  ? LiquidGlassSettings(
                      thickness: 10,
                      blur: 65,
                      glassColor: const ui.Color.fromARGB(
                        120,
                        0,
                        0,
                        0,
                      ), // Darker - increased alpha from 61 to 120
                      lightIntensity: 0.2, // Reduced from 0.3
                      saturation: 1.5,
                      refractiveIndex: 1.05,
                    )
                  : LiquidGlassSettings(
                      thickness: 10,
                      blur: 10,
                      glassColor: const ui.Color.fromARGB(
                        80,
                        0,
                        0,
                        0,
                      ), // Darker - increased alpha from 21 to 80
                      lightIntensity: 0.05, // Reduced from 0.1
                      saturation: 1.0,
                      refractiveIndex: 1.05,
                    ),
              child: Container(), // Empty container - icon is rendered on top
            ),
            // Slanted border highlight effect (stronger at top-left edge)
            ClipOval(
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(width: 1.5, color: Colors.transparent),
                  gradient: RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.2,
                    stops: const [0.0, 0.35, 0.6, 1.0],
                    colors: [
                      // Bright white highlight at top-left edge
                      const ui.Color.fromARGB(
                        255,
                        58,
                        58,
                        58,
                      ).withOpacity(isSelected ? 0.6 : 0.45),
                      // Fading along the border
                      const ui.Color.fromARGB(
                        255,
                        42,
                        42,
                        42,
                      ).withOpacity(isSelected ? 0.3 : 0.2),
                      // More transparent
                      const ui.Color.fromARGB(
                        255,
                        56,
                        56,
                        56,
                      ).withOpacity(isSelected ? 0.12 : 0.08),
                      // Transparent at bottom-right
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Angled/sloped gradient overlay for the main shine effect
            ClipOval(
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
                    colors: [
                      // Bright white shine at top-left - more intense
                      Colors.white.withOpacity(isSelected ? 0.4 : 0.35),
                      // Quick transition
                      Colors.white.withOpacity(isSelected ? 0.3 : 0.2),
                      // More transparent in middle (where icon is)
                      Colors.white.withOpacity(isSelected ? 0.08 : 0.05),
                      // Fading
                      Colors.white.withOpacity(isSelected ? 0.35 : 0.25),
                      // Transparent at bottom-right
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // Icon on top to ensure it's always bright and visible
            Center(
              child: Icon(
                icon,
                color: Colors.white.withOpacity(1.0), // Keep icon fully bright
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmallButton(
    BuildContext context, {
    required VoidCallback? onPressed,
    required String label,
    required AppColors colors,
    bool isPrimary = false,
  }) {
    final isDisabled = onPressed == null;

    return SizedBox(
      width: 90, // Fixed width to make buttons identical
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isDisabled
                  ? Colors.white.withValues(alpha: 0.1)
                  : isPrimary
                  ? colors.accent.withValues(alpha: 0.4)
                  : Colors.white.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onPressed,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 6,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  gradient: isDisabled
                      ? null
                      : isPrimary
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            colors.accent,
                            colors.accent.withValues(alpha: 0.8),
                          ],
                        )
                      : LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            colors.panel.withValues(alpha: 0.6),
                            colors.panel.withValues(alpha: 0.4),
                          ],
                        ),
                  color: isDisabled
                      ? colors.panel.withValues(alpha: 0.3)
                      : null,
                ),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isDisabled
                          ? colors.muted.withValues(alpha: 0.4)
                          : isPrimary
                          ? const Color(
                              0xFFFFFFFF,
                            ) // Explicit white for Remove button
                          : colors.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImagePainter extends CustomPainter {
  final ui.Image image;

  _ImagePainter(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    final imageAspectRatio = image.width / image.height;
    final displayAspectRatio = size.width / size.height;

    double displayedWidth, displayedHeight, offsetX, offsetY;

    if (imageAspectRatio > displayAspectRatio) {
      displayedWidth = size.width;
      displayedHeight = size.width / imageAspectRatio;
      offsetX = 0;
      offsetY = (size.height - displayedHeight) / 2;
    } else {
      displayedHeight = size.height;
      displayedWidth = size.height * imageAspectRatio;
      offsetX = (size.width - displayedWidth) / 2;
      offsetY = 0;
    }

    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dstRect = Rect.fromLTWH(
      offsetX,
      offsetY,
      displayedWidth,
      displayedHeight,
    );

    canvas.drawImageRect(image, srcRect, dstRect, Paint());
  }

  @override
  bool shouldRepaint(_ImagePainter oldDelegate) => oldDelegate.image != image;
}

class _DrawingImagePainter extends CustomPainter {
  final ui.Image image;
  final List<Path> drawingPaths;
  final Path? currentPath;
  final File imageFile;

  _DrawingImagePainter(
    this.image,
    this.drawingPaths,
    this.currentPath,
    this.imageFile,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final imageAspectRatio = image.width / image.height;
    final displayAspectRatio = size.width / size.height;

    double displayedWidth, displayedHeight, offsetX, offsetY;

    if (imageAspectRatio > displayAspectRatio) {
      displayedWidth = size.width;
      displayedHeight = size.width / imageAspectRatio;
      offsetX = 0;
      offsetY = (size.height - displayedHeight) / 2;
    } else {
      displayedHeight = size.height;
      displayedWidth = size.height * imageAspectRatio;
      offsetX = (size.width - displayedWidth) / 2;
      offsetY = 0;
    }

    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dstRect = Rect.fromLTWH(
      offsetX,
      offsetY,
      displayedWidth,
      displayedHeight,
    );

    canvas.drawImageRect(image, srcRect, dstRect, Paint());

    final fillPaint = Paint()
      ..color = Colors.red.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill;

    final combinedPath = Path();
    for (final path in drawingPaths) {
      combinedPath.addPath(path, Offset.zero);
    }
    if (drawingPaths.isNotEmpty) {
      canvas.drawPath(combinedPath, fillPaint);
    }

    if (currentPath != null) {
      canvas.drawPath(currentPath!, fillPaint);
    }

    final strokePaint = Paint()
      ..color = Colors.red.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (drawingPaths.isNotEmpty) {
      canvas.drawPath(combinedPath, strokePaint);
    }
    if (currentPath != null) {
      canvas.drawPath(currentPath!, strokePaint);
    }
  }

  @override
  bool shouldRepaint(_DrawingImagePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.drawingPaths != drawingPaths ||
      oldDelegate.currentPath != currentPath;
}
