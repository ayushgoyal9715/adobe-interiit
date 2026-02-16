// Move Screen
// - Top header with undo/redo buttons, "Move" title, and menu button
// - Large canvas/preview area for image and mask overlay
// - Controls for mask confirmation, depth-aware toggle, and move execution
// - Preview overlay with accept/cancel buttons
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
import '../../../core/models/image_state.dart';
import '../../../core/services/sam_service.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/mask_utils.dart';
import '../../../core/utils/coordinate_utils.dart';
import '../../../core/isolates/isolate_communication.dart';
import '../../../core/utils/progress_tracker.dart';
import '../../../services/move_service.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../agent/widgets/agent_plan_stepper.dart';

class MoveScreen extends StatefulWidget {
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

  const MoveScreen({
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
  State<MoveScreen> createState() => _MoveScreenState();
}

class _MoveScreenState extends State<MoveScreen> {
  List<List<bool>> _moveMask = [];
  List<List<bool>> _moveOriginalMask = [];
  List<Offset> _moveTapPoints = [];
  List<List<List<bool>>> _moveMaskSegments = [];
  List<List<List<bool>>> _moveOriginalMaskSegments = [];
  Offset? _moveDestination;
  bool _moveMaskConfirmed = false;
  bool _useDepthAware = true;
  bool _isMoving = false;
  bool _isProcessing = false;

  ui.Image? _displayImage;
  ui.Image? _maskOverlayImage;
  final GlobalKey _dragDropImageKey = GlobalKey();

  // Services
  final SamService _samService = SamService();
  final MoveService _moveService = MoveService();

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
    if (widget.imageState.selectedImage != null) {
      _loadDisplayImage();
      _initializeSAMSession();
    }
    widget.imageState.addListener(_onImageStateChanged);
    _applyAgentDefaults();
  }

  @override
  void dispose() {
    widget.imageState.removeListener(_onImageStateChanged);
    _displayImage?.dispose();
    _maskOverlayImage?.dispose();
    super.dispose();
  }

  void _onImageStateChanged() {
    if (widget.imageState.selectedImage != null) {
      _loadDisplayImage();
      _initializeSAMSession();
    }
    setState(() {
      _hasUnsavedChanges = _checkForUnsavedChanges();
    });
  }

  Future<void> _initializeSAMSession() async {
    if (widget.imageState.selectedImage == null) return;
    try {
      await _samService.initSession(widget.imageState.selectedImage!);
    } catch (e) {
      print('[MoveScreen] Error initializing SAM session: $e');
    }
  }

  void _applyAgentDefaults() {
    if (!widget.isAgentMode) return;
    // Agent defaults can be added here if needed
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
        _moveTapPoints.add(imageCoords);
        _moveOriginalMaskSegments.add(mask);
        _moveMaskSegments.add(dilatedMask);

        if (_moveOriginalMaskSegments.length == 1) {
          _moveOriginalMask = mask;
        } else {
          _moveOriginalMask = combineMasks(_moveOriginalMask, mask);
        }

        if (_moveMaskSegments.length == 1) {
          _moveMask = dilatedMask;
        } else {
          _moveMask = combineMasks(_moveMask, dilatedMask);
        }
      });
      await _updateMoveMaskOverlay();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error generating mask: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _onMoveDestinationTap(Offset localPosition) async {
    if (widget.imageState.selectedImage == null ||
        _moveOriginalMask.isEmpty ||
        !_moveMaskConfirmed) {
      return;
    }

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

    setState(() {
      _moveDestination = imageCoords;
    });

  }

  Offset? _calculateMaskCentroid(List<List<bool>> mask) {
    if (mask.isEmpty || mask[0].isEmpty) return null;

    int sumX = 0;
    int sumY = 0;
    int count = 0;

    for (int y = 0; y < mask.length; y++) {
      for (int x = 0; x < mask[y].length; x++) {
        if (mask[y][x]) {
          sumX += x;
          sumY += y;
          count++;
        }
      }
    }

    if (count == 0) return null;

    return Offset(sumX / count, sumY / count);
  }

  Future<void> _executeMove() async {
    if (widget.imageState.selectedImage == null ||
        _moveOriginalMask.isEmpty ||
        _moveDestination == null) {
      return;
    }

    final centroid = _calculateMaskCentroid(_moveOriginalMask);
    if (centroid == null) {
      return;
    }

    setState(() {
      _isMoving = true;
    });

    try {
      final resultFile = await _moveService.moveObject(
        imageFile: widget.imageState.selectedImage!,
        mask: _moveOriginalMask,
        startX: centroid.dx.round(),
        startY: centroid.dy.round(),
        endX: _moveDestination!.dx.round(),
        endY: _moveDestination!.dy.round(),
        useDepthAware: _useDepthAware,
      );

      final decodedResult = await decodeImageFile(resultFile);
      if (decodedResult != null) {
        const maxDisplaySize = 1920;
        img.Image processedResult = decodedResult;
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

        if (mounted) {
          // Directly set the processed image to imageState
          widget.imageState.setProcessedImage(resultFile);
          setState(() {
            _isMoving = false;
            // Clear mask and destination after successful move
            _moveDestination = null;
            _maskOverlayImage?.dispose();
            _maskOverlayImage = null;
            _moveMask = [];
            _moveOriginalMask = [];
            _moveTapPoints.clear();
            _moveMaskSegments.clear();
            _moveOriginalMaskSegments.clear();
            _moveMaskConfirmed = false;
            _hasUnsavedChanges = _checkForUnsavedChanges();
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isMoving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error moving object: $e')),
      );
    }
  }


  void _clearMoveMask() {
    setState(() {
      _moveMask = [];
      _moveOriginalMask = [];
      _moveTapPoints.clear();
      _moveMaskSegments.clear();
      _moveOriginalMaskSegments.clear();
      _moveDestination = null;
      _moveMaskConfirmed = false;
    });
    _updateMoveMaskOverlay();
  }

  String _getMoveInstructionText() {
    if (_moveOriginalMask.isEmpty) {
      return 'Tap on objects to add to mask';
    } else if (!_moveMaskConfirmed) {
      return 'Tap to add more, or tap "Confirm Mask" to proceed';
    } else if (_moveDestination == null) {
      return 'Tap on destination to move the object';
    } else {
      return 'Tap Move to execute, or tap destination again to change';
    }
  }

  Future<void> _updateMoveMaskOverlay() async {
    if (widget.imageState.selectedImage == null || _moveMask.isEmpty) {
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

    List<List<bool>> processedMask = _moveMask;
    if (_moveMask.length != imageHeight ||
        (_moveMask.isNotEmpty && _moveMask[0].length != imageWidth)) {
      processedMask = resizeMask(
        _moveMask,
        _moveMask.length,
        _moveMask.isNotEmpty ? _moveMask[0].length : 0,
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
              ((originalPixel.r * 0.5).clamp(0, 255).toInt()),
              ((originalPixel.g * 0.5).clamp(0, 255).toInt()),
              ((originalPixel.b * 0.5 + 255 * 0.5).clamp(0, 255).toInt()),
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

  bool _checkForUnsavedChanges() {
    final currentProcessedImage = widget.imageState.processedImage;
    final hasImageChanges = currentProcessedImage != _savedProcessedImage;
    return hasImageChanges;
  }

  void _onFeatureSave() async {
    if (widget.imageState.processedImage != null) {
      widget.imageState.commitProcessedImageAsBase(clearHistory: true);
      _savedProcessedImage = widget.imageState.selectedImage;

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
      final result = await ExifSaveService.saveImageWithExif(
        imageFile: imageToSave,
        editState: null, // Move doesn't have spatial edit state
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
    _clearMoveMask();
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
        child: Stack(
        children: [
          Column(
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
                const AgentPlanStepper(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                ),
              Expanded(
                child: Center(
                  child: Hero(
                    tag: 'editor_image_hero',
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      child: _buildMoveImageDisplay(context, colors),
                    ),
                  ),
                ),
              ),
              _buildMoveControls(context, colors),
              // Feature Action Bar (shown when not in agent mode)
              if (!widget.isAgentMode)
                FeatureActionBar(
                  featureName: 'Move',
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
                  isBusy: _isProcessing || _isMoving,
                ),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildMoveImageDisplay(BuildContext context, AppColors colors) {
    return GestureDetector(
      key: _dragDropImageKey,
      onTapDown: !_isProcessing &&
              !_isMoving &&
              !_moveMaskConfirmed
          ? (details) => _onImageTapForMask(details.localPosition)
          : !_isProcessing &&
                  !_isMoving &&
                  _moveMaskConfirmed &&
                  _moveDestination == null
              ? (details) => _onMoveDestinationTap(details.localPosition)
              : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxHeight: double.infinity),
          child: _isProcessing || _isMoving
              ? LoadingOverlay(
                  isVisible: true,
                  tracker: _progressTracker,
                  backgroundColor: Colors.grey[300],
                  opacity: 1.0,
                  showOnlyAnimation: true,
                )
              : Stack(
                children: [
                  widget.imageState.processedImage != null
                      ? ImageDisplay(
                          imageFile: widget.imageState.processedImage!,
                          fit: BoxFit.contain,
                        )
                      : _maskOverlayImage != null
                          ? LayoutBuilder(
                              builder: (context, constraints) {
                                return CustomPaint(
                                  size: Size(
                                      constraints.maxWidth, constraints.maxHeight),
                                  painter: _ImagePainter(_maskOverlayImage!),
                                );
                              },
                            )
                          : _displayImage != null
                              ? LayoutBuilder(
                                  builder: (context, constraints) {
                                    return CustomPaint(
                                      size: Size(constraints.maxWidth,
                                          constraints.maxHeight),
                                      painter: _ImagePainter(_displayImage!),
                                    );
                                  },
                                )
                              : widget.imageState.selectedImage != null
                                  ? ImageDisplay(
                                      imageFile: widget.imageState.selectedImage!,
                                      fit: BoxFit.contain,
                                    )
                                  : const Center(
                                      child: LottieLoadingWidget(width: 80, height: 80),
                                    ),
                  if (_moveDestination != null)
                    _buildDestinationIndicator(colors),
                  if (_getMoveInstructionText().isNotEmpty)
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
                          color: colors.accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _getMoveInstructionText(),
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

  Widget _buildDestinationIndicator(AppColors colors) {
    if (_moveDestination == null || widget.imageState.selectedImage == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<img.Image?>(
      future: decodeImageFile(widget.imageState.selectedImage!),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data == null) {
          return const SizedBox.shrink();
        }

        final image = snapshot.data!;
        final imageWidth = image.width.toDouble();
        final imageHeight = image.height.toDouble();

        return LayoutBuilder(
          builder: (context, constraints) {
            final RenderBox? renderBox =
                _dragDropImageKey.currentContext?.findRenderObject() as RenderBox?;
            final displaySize = renderBox?.size ?? constraints.biggest;

            if (displaySize.isEmpty) return const SizedBox.shrink();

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

            final displayX =
                offsetX + (_moveDestination!.dx / imageWidth * displayedWidth);
            final displayY =
                offsetY + (_moveDestination!.dy / imageHeight * displayedHeight);

            return Positioned.fill(
              child: Transform.translate(
                offset: Offset(displayX - 8, displayY - 8),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // White dot with black border
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black,
                            width: 2,
                          ),
                        ),
                      ),
                      // Smaller black dot in the center
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMoveControls(BuildContext context, AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_moveOriginalMask.isNotEmpty && !_moveMaskConfirmed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
              decoration: const BoxDecoration(
                color: Colors.transparent,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Depth Aware',
                    style: TextStyle(
                      color: colors.text,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  Transform.scale(
                    scale: 0.8,
                    child: Switch(
                      value: _useDepthAware,
                      onChanged: (value) {
                        setState(() {
                          _useDepthAware = value;
                        });
                      },
                      activeColor: colors.accent,
                    ),
                  ),
                ],
              ),
            ),
          if (_moveOriginalMask.isNotEmpty && !_moveMaskConfirmed)
            const SizedBox(height: 16),
          Row(
            mainAxisAlignment: _moveMaskConfirmed && _moveDestination == null
                ? MainAxisAlignment.center
                : MainAxisAlignment.spaceBetween,
            children: [
              if (_moveOriginalMask.isNotEmpty)
                _buildSmallButton(
                  context,
                  onPressed: widget.imageState.selectedImage == null ||
                          _isProcessing ||
                          _isMoving
                      ? null
                      : _clearMoveMask,
                  label: 'Clear',
                  colors: colors,
                ),
              if (_moveOriginalMask.isNotEmpty && !_moveMaskConfirmed)
                _buildSmallButton(
                  context,
                  onPressed: widget.imageState.selectedImage == null ||
                          _isProcessing ||
                          _isMoving
                      ? null
                        : () {
                          setState(() {
                            _moveMaskConfirmed = true;
                          });
                        },
                  label: 'Confirm Mask',
                  colors: colors,
                  isPrimary: true,
                ),
              if (_moveDestination != null && _moveMaskConfirmed)
                _buildSmallButton(
                  context,
                  onPressed: _moveOriginalMask.isEmpty ||
                          widget.imageState.selectedImage == null ||
                          _isProcessing ||
                          _isMoving
                      ? null
                      : _executeMove,
                  label: 'Move',
                  colors: colors,
                  isPrimary: true,
                ),
            ],
          ),
        ],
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
      width: 110, // Fixed width to accommodate longer labels like "Confirm Mask"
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
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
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
                  color: isDisabled ? colors.panel.withValues(alpha: 0.3) : null,
                ),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isDisabled
                          ? colors.muted.withValues(alpha: 0.4)
                          : isPrimary
                              ? const Color(0xFFFFFFFF) // Explicit white for primary button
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

