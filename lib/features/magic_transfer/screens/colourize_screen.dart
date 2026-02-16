// Colourize Screen
// - Top header with undo/redo buttons, "Colourize" title
// - Large canvas/preview area for image and mask overlay
// - Recolor UI with masking controls and colorize button
// - FeatureActionBar for save/cancel at bottom

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/headers/editor_header.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/widgets/image_canvas.dart';
import '../../../core/widgets/loading_overlay.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/models/image_state.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../agent/widgets/agent_plan_stepper.dart';
import '../../../core/services/sam_service.dart';
import '../../../core/services/colorization_service.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/models/feature_state_cache.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/mask_utils.dart';
import '../../../core/utils/coordinate_utils.dart';
import '../widgets/recolor_ui.dart';
import '../widgets/mask_painter.dart';

enum RecolorMaskSubMode { mask, paint }

class ColourizeScreen extends StatefulWidget {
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

  const ColourizeScreen({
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
  State<ColourizeScreen> createState() => _ColourizeScreenState();
}

class _ColourizeScreenState extends State<ColourizeScreen> {
  // Mask state
  List<List<bool>>? _currentMask;
  bool _maskingEnabled = false;
  bool _isCreatingMask = false;
  RecolorMaskSubMode _maskSubMode = RecolorMaskSubMode.mask;
  final GlobalKey _imageKey = GlobalKey();
  ui.Image? _maskOverlayImage;

  // Drawing state for paint mode
  final List<Path> _drawingPaths = [];
  Path? _currentPath;

  // Colorization state
  bool _isColorizing = false;
  String? _colorizationError;
  final ColorizationService _colorizationService = ColorizationService();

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
    _maskOverlayImage?.dispose();
    widget.imageState.removeListener(_onImageStateChanged);
    super.dispose();
  }

  void _applyAgentDefaults({bool shouldRebuild = false}) {
    if (!widget.isAgentMode) return;

    void updateState() {
      final params = widget.agentStepParams ?? const <String, dynamic>{};
      
      // Handle masking parameter
      final masking = params['masking'] as String?;
      if (masking != null) {
        _maskingEnabled = masking == 'masked_area';
      } else {
        // Fallback to maskingEnabled boolean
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

  /// Get current parameters for colourize feature
  Map<String, dynamic> _getCurrentFeatureParameters() {
    return {
      'maskingEnabled': _maskingEnabled,
    };
  }

  /// Save current feature state
  void _saveCurrentFeatureState() {
    final currentParams = _getCurrentFeatureParameters();
    final processedImage = widget.imageState.processedImage;

    _featureStateCache.saveState(
      featureName: 'Colourize',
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
    final savedParams = _featureStateCache.loadState('Colourize');
    if (savedParams != null) {
      _maskingEnabled = savedParams['maskingEnabled'] ?? false;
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
      featureName: 'Colourize',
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
        editState: null, // Colourize doesn't have spatial edit state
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
    _revertToSavedState();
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
      print('[Colourize] Error creating mask: $e');
      setState(() {
        _isCreatingMask = false;
        _colorizationError = 'Failed to create mask: ${e.toString()}';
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

      // In paint mode, show blended overlay like remove feature
      // In mask mode, show red overlay
      final overlay = img.Image(width: width, height: height, numChannels: 4);

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final originalPixel = originalImage.getPixel(x, y);
          if (y < mask.length && x < mask[y].length && mask[y][x]) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              // Blended overlay like remove feature (red tinted)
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
              // Red overlay for mask mode
              overlay.setPixel(x, y, img.ColorRgba8(255, 0, 0, 200));
            }
          } else {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              // Show original pixel in paint mode when not masked (ensure RGBA)
              overlay.setPixel(
                x,
                y,
                img.ColorRgba8(
                  originalPixel.r.toInt(),
                  originalPixel.g.toInt(),
                  originalPixel.b.toInt(),
                  255,
                ),
              );
            } else {
              overlay.setPixel(x, y, img.ColorRgba8(0, 0, 0, 0));
            }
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
      var decodedImage = await decodeImageFile(widget.imageState.selectedImage!);
      if (decodedImage == null) return;

      final imageWidth = decodedImage.width;
      final imageHeight = decodedImage.height;

      final RenderBox? renderBox =
          _imageKey.currentContext?.findRenderObject() as RenderBox?;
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

      // Fill inside paths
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
            final imageX = ((px - offsetX) / displayedWidth * imageWidth).round();
            final imageY = ((py - offsetY) / displayedHeight * imageHeight).round();

            if (imageX >= 0 &&
                imageX < imageWidth &&
                imageY >= 0 &&
                imageY < imageHeight) {
              mask[imageY][imageX] = true;
            }
          }
        }
      }

      // Add stroke (brush stroke)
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
      final strokeByteData =
          await strokeImage.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (strokeByteData != null) {
        final strokePixels = strokeByteData.buffer.asUint8List();
        for (int py = 0; py < displayedHeight.round(); py++) {
          for (int px = 0; px < displayedWidth.round(); px++) {
            final pixelIndex = (py * displayedWidth.round() + px) * 4;
            final alpha = strokePixels[pixelIndex + 3];

            if (alpha > 128) {
              final imageX =
                  ((px - offsetX) / displayedWidth * imageWidth).round();
              final imageY =
                  ((py - offsetY) / displayedHeight * imageHeight).round();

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

      List<List<bool>> finalMask;
      if (_currentMask != null) {
        finalMask = combineMasks(_currentMask!, mask);
      } else {
        finalMask = mask;
      }

      setState(() {
        _currentMask = finalMask;
        // Clear drawing paths after converting to mask
        _drawingPaths.clear();
        _currentPath = null;
      });

      await _updateMaskOverlay();
    } catch (e) {
      print('[Colourize] Error converting paths to mask: $e');
    }
  }

  Future<void> _handleColorize() async {
    final baseImage =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    if (baseImage == null) {
      setState(() {
        _colorizationError = 'Please select an image first';
      });
      return;
    }

    setState(() {
      _isColorizing = true;
      _colorizationError = null;
    });

    try {
      final colorizedImage = await _colorizationService.colorize(
        baseImage,
        mask: _currentMask,
      );

      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final outputFile = File('${tempDir.path}/colorized_$timestamp.png');
      final encoded = img.encodePng(colorizedImage);
      await outputFile.writeAsBytes(encoded);

      widget.imageState.setProcessedImage(outputFile);

      setState(() {
        _hasUnsavedChanges = _checkForUnsavedChanges();
        _isColorizing = false;
        // Don't clear mask data after colorizing - keep it so user can see what was colorized
        // But clear the mask overlay image so it doesn't cover the colorized result
        _maskOverlayImage?.dispose();
        _maskOverlayImage = null;
        // Only clear drawing paths
        _drawingPaths.clear();
        _currentPath = null;
        // Keep masking enabled so user can continue editing if needed
      });
    } catch (e) {
      print('[Colourize] Error colorizing image: $e');
      setState(() {
        _isColorizing = false;
        _colorizationError = 'Failed to colorize image: ${e.toString()}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    final baseImageForOverlay =
        widget.imageState.processedImage ?? widget.imageState.selectedImage;
    
    // Mask overlay (show in both modes once mask exists, but not when colorized result exists)
    Widget? maskOverlay;
    if (_currentMask != null &&
        _maskOverlayImage != null &&
        baseImageForOverlay != null &&
        widget.imageState.processedImage == null &&
        !_isShowingOriginal &&
        !_isColorizing &&
        !_isCreatingMask) {
      maskOverlay = ListenableBuilder(
        listenable: widget.imageState,
        builder: (context, _) {
          if (_maskOverlayImage == null || _currentMask == null) {
            return const SizedBox.shrink();
          }
          // In paint mode, show full blended image (like remove feature)
          // In mask mode, show red overlay on top
          if (_maskSubMode == RecolorMaskSubMode.paint) {
            return Positioned.fill(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return CustomPaint(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    painter: _BlendedImagePainter(_maskOverlayImage!),
                  );
                },
              ),
            );
          } else {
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
          }
        },
      );
    }

    // Drawing overlay for paint mode - only show while actively drawing (when paths exist but mask not yet created)
    Widget? drawingOverlay;
    if (_maskSubMode == RecolorMaskSubMode.paint &&
        _maskingEnabled &&
        baseImageForOverlay != null &&
        !_isShowingOriginal &&
        !_isColorizing &&
        !_isCreatingMask &&
        (_drawingPaths.isNotEmpty || _currentPath != null) &&
        _currentMask == null) {
      drawingOverlay = Positioned.fill(
        child: GestureDetector(
          onPanStart: (details) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              final RenderBox? renderBox =
                  _imageKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox != null) {
                final localPosition = renderBox.globalToLocal(details.globalPosition);
                _onDrawingStart(localPosition);
              }
            }
          },
          onPanUpdate: (details) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              final RenderBox? renderBox =
                  _imageKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox != null) {
                final localPosition = renderBox.globalToLocal(details.globalPosition);
                _onDrawingUpdate(localPosition);
              }
            }
          },
          onPanEnd: (_) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              _onDrawingEnd();
            }
          },
          child: CustomPaint(
            painter: _DrawingOverlayPainter(
              baseImageForOverlay!,
              _drawingPaths,
              _currentPath,
            ),
          ),
        ),
      );
    }
    
    // Gesture detector for paint mode when no drawing is active (to start drawing)
    Widget? paintGestureDetector;
    if (_maskSubMode == RecolorMaskSubMode.paint &&
        _maskingEnabled &&
        baseImageForOverlay != null &&
        !_isShowingOriginal &&
        !_isColorizing &&
        !_isCreatingMask &&
        _drawingPaths.isEmpty &&
        _currentPath == null) {
      paintGestureDetector = Positioned.fill(
        child: GestureDetector(
          onPanStart: (details) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              final RenderBox? renderBox =
                  _imageKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox != null) {
                final localPosition = renderBox.globalToLocal(details.globalPosition);
                _onDrawingStart(localPosition);
              }
            }
          },
          onPanUpdate: (details) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              final RenderBox? renderBox =
                  _imageKey.currentContext?.findRenderObject() as RenderBox?;
              if (renderBox != null) {
                final localPosition = renderBox.globalToLocal(details.globalPosition);
                _onDrawingUpdate(localPosition);
              }
            }
          },
          onPanEnd: (_) {
            if (_maskSubMode == RecolorMaskSubMode.paint) {
              _onDrawingEnd();
            }
          },
          child: Container(color: Colors.transparent),
        ),
      );
    }

    Widget? colorizingOverlay;
    if (_isColorizing && !_isShowingOriginal) {
      colorizingOverlay = Positioned.fill(
        child: LoadingOverlay(isVisible: true, message: 'Colorizing image...'),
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
            isProcessing: _isColorizing,
            isCreatingMask: _isCreatingMask,
            onLongPressStart: _maskingEnabled &&
                    !_isColorizing &&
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
                    !_isColorizing &&
                    !_isCreatingMask
                ? null
                : () {
                    setState(() {
                      _isShowingOriginal = false;
                    });
                  },
            onTapDown: _maskingEnabled &&
                    _maskSubMode == RecolorMaskSubMode.mask &&
                    !_isColorizing &&
                    !_isCreatingMask &&
                    widget.imageState.selectedImage != null
                ? (details) => _handleImageTap(details.localPosition)
                : null,
            overlay: _isColorizing
                ? colorizingOverlay
                : (drawingOverlay != null || paintGestureDetector != null
                    ? Stack(children: [
                        if (maskOverlay != null) maskOverlay!,
                        if (drawingOverlay != null) drawingOverlay!,
                        if (paintGestureDetector != null) paintGestureDetector!,
                      ])
                    : (maskOverlay ?? colorizingOverlay)),
            imageKey: _imageKey,
          ),
          RecolorUI(
            imageState: widget.imageState,
            isColorizing: _isColorizing,
            colorizationError: _colorizationError,
            onColorize: _handleColorize,
            maskingEnabled: _maskingEnabled,
            currentMask: _currentMask,
            onMaskingEnabledChanged: (enabled) {
              setState(() {
                _maskingEnabled = enabled;
                if (!enabled) {
                  _currentMask = null;
                  _drawingPaths.clear();
                  _currentPath = null;
                  _updateMaskOverlay();
                }
              });
            },
            onMaskCleared: () {
              setState(() {
                _currentMask = null;
                _drawingPaths.clear();
                _currentPath = null;
              });
              _updateMaskOverlay();
            },
            maskSubMode: _maskSubMode,
            onMaskSubModeChanged: (mode) {
              setState(() {
                _maskSubMode = mode;
                // Automatically enable masking when a mode is selected
                _maskingEnabled = true;
                // Clear opposite mode's data when switching
                if (mode == RecolorMaskSubMode.mask) {
                  _drawingPaths.clear();
                  _currentPath = null;
                } else {
                  // Don't clear mask when switching to paint mode - keep existing mask if any
                  // Only clear drawing paths
                  _drawingPaths.clear();
                  _currentPath = null;
                  // Update overlay to show blended mask if it exists
                  _updateMaskOverlay();
                }
              });
            },
          ),
          // Feature Action Bar (shown when not in agent mode)
          if (!widget.isAgentMode)
            FeatureActionBar(
              featureName: 'Colourize',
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
              isBusy: _isColorizing,
            ),
        ],
      ),
      ),
    );
  }
}

class _BlendedImagePainter extends CustomPainter {
  final ui.Image image;

  _BlendedImagePainter(this.image);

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
  bool shouldRepaint(_BlendedImagePainter oldDelegate) => oldDelegate.image != image;
}

class _DrawingOverlayPainter extends CustomPainter {
  final File imageFile;
  final List<Path> drawingPaths;
  final Path? currentPath;

  _DrawingOverlayPainter(
    this.imageFile,
    this.drawingPaths,
    this.currentPath,
  );

  @override
  void paint(Canvas canvas, Size size) {
    // Draw filled paths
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

    // Draw stroke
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
  bool shouldRepaint(_DrawingOverlayPainter oldDelegate) =>
      oldDelegate.drawingPaths != drawingPaths ||
      oldDelegate.currentPath != currentPath;
}

