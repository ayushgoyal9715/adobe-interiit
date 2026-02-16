// Reusable loading overlay widget
// Reduces duplication across the codebase
// Enhanced with progress support

import 'package:flutter/material.dart';
import '../utils/progress_tracker.dart';
import 'progressive_loader.dart';
import 'lottie_loading_widget.dart';

class LoadingOverlay extends StatelessWidget {
  final bool isVisible;
  final String? message;
  final double? progress; // 0.0 to 1.0, optional for simple progress
  final ProgressTracker? tracker; // Optional progress tracker for multi-step
  final double opacity;
  final Color? backgroundColor;
  final Color? indicatorColor;
  final Color? textColor;
  final bool showOnlyAnimation;

  const LoadingOverlay({
    super.key,
    required this.isVisible,
    this.message,
    this.progress,
    this.tracker,
    this.opacity = 0.5,
    this.backgroundColor,
    this.indicatorColor,
    this.textColor,
    this.showOnlyAnimation = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    // Use progressive loader if tracker is provided
    if (tracker != null) {
      return ProgressiveLoader(
        tracker: tracker!,
        indicatorColor: indicatorColor,
        textColor: textColor,
        backgroundColor: backgroundColor,
        opacity: opacity,
        showOnlyAnimation: showOnlyAnimation,
      );
    }

    // Use simple progressive loader if progress is provided
    if (progress != null) {
      return SimpleProgressiveLoader(
        progress: progress!,
        message: message,
        indicatorColor: indicatorColor,
        textColor: textColor,
        backgroundColor: backgroundColor,
        opacity: opacity,
      );
    }

    // Default simple loading indicator
    final bgColor = backgroundColor ?? Colors.black;
    final txtColor = textColor ?? Colors.white;

    return Container(
      color: bgColor.withValues(alpha: opacity),
      child: Center(
        child: showOnlyAnimation
            ? const LottieLoadingWidget(
                width: 80,
                height: 80,
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LottieLoadingWidget(
                    width: 80,
                    height: 80,
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 16),
                    Text(message!, style: TextStyle(color: txtColor, fontSize: 16)),
                  ],
                ],
              ),
      ),
    );
  }
}
