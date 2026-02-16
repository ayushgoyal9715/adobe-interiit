// Common image canvas/preview widget
// Used by both Magic Transfer and Spatial Edit screens
// - Displays image with white background
// - Supports long-press to show original image
// - Supports tap gestures
// - Shows loading and processing overlays

import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../models/image_state.dart';
import 'image_display.dart';
import 'loading_overlay.dart';

class ImageCanvas extends StatelessWidget {
  final ImageState imageState;
  final File? originalImage;
  final File? savedImage; // Saved processed image to show when available
  final bool isShowingOriginal;
  final bool isProcessing;
  final bool isCreatingMask;
  final VoidCallback? onLongPressStart;
  final VoidCallback? onLongPressEnd;
  final Function(TapDownDetails)? onTapDown;
  final Widget? overlay;
  final GlobalKey? imageKey;

  const ImageCanvas({
    super.key,
    required this.imageState,
    this.originalImage,
    this.savedImage,
    this.isShowingOriginal = false,
    this.isProcessing = false,
    this.isCreatingMask = false,
    this.onLongPressStart,
    this.onLongPressEnd,
    this.onTapDown,
    this.overlay,
    this.imageKey,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Expanded(
      child: Center(
        child: Hero(
          tag: 'editor_image_hero',
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.whiteBackground,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: onTapDown,
                onLongPressStart: onLongPressStart != null
                    ? (_) => onLongPressStart!()
                    : null,
                onLongPressEnd: onLongPressEnd != null
                    ? (_) => onLongPressEnd!()
                    : null,
                child: Stack(
                  children: [
                    // Hide image when processing or creating mask, show only loading indicator
                    if (!isProcessing && !isCreatingMask)
                      ListenableBuilder(
                        listenable: imageState,
                        builder: (context, _) {
                          // Show original image on long press, otherwise show saved/processed/current image
                          final imageToShow = isShowingOriginal && originalImage != null
                              ? originalImage!
                              : (savedImage != null && savedImage!.existsSync()
                                  ? savedImage!
                                  : (imageState.processedImage ?? imageState.selectedImage));

                          return ImageDisplay(
                            imageFile: imageToShow,
                            assetPath: imageToShow == null ? 'assets/placeholder.jpg' : null,
                            fit: BoxFit.contain,
                            imageKey: imageKey,
                          );
                        },
                      ),
                    // Show "Original Image" heading when long pressing
                    if (isShowingOriginal)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'Original Image',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 12,
                                ),
                          ),
                        ),
                      ),
                    // Custom overlay (e.g., mask overlay, colorizing overlay)
                    // Hide custom overlay during processing to show loading animation
                    if (overlay != null && !isProcessing && !isCreatingMask) overlay!,
                    // Loading overlay - always show when processing, even if custom overlay exists
                    LoadingOverlay(
                      isVisible: (isProcessing || isCreatingMask) && !isShowingOriginal,
                      message: isCreatingMask ? 'Creating mask...' : 'Processing...',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

