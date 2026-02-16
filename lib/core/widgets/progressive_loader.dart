// Progressive loading indicator widget with multi-step progress tracking
// Shows step-by-step progress with percentage and status messages

import 'package:flutter/material.dart';
import '../utils/progress_tracker.dart';
import 'lottie_loading_widget.dart';

/// Progressive loader widget that displays multi-step progress
class ProgressiveLoader extends StatelessWidget {
  final ProgressTracker tracker;
  final Color? indicatorColor;
  final Color? textColor;
  final Color? backgroundColor;
  final double opacity;
  final bool showPercentage;
  final bool showStageList;
  final bool showOnlyAnimation;

  const ProgressiveLoader({
    super.key,
    required this.tracker,
    this.indicatorColor,
    this.textColor,
    this.backgroundColor,
    this.opacity = 0.85,
    this.showPercentage = true,
    this.showStageList = false,
    this.showOnlyAnimation = false,
  });

  @override
  Widget build(BuildContext context) {
    final indColor = indicatorColor ?? Colors.white;
    final txtColor = textColor ?? Colors.white;
    final bgColor = backgroundColor ?? Colors.black;

    return StreamBuilder<ProgressState>(
      stream: tracker.stream,
      initialData: tracker.currentState,
      builder: (context, snapshot) {
        final state = snapshot.data ?? tracker.currentState;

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
                      // Lottie loading animation with percentage
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          const LottieLoadingWidget(
                            width: 80,
                            height: 80,
                          ),
                          if (showPercentage)
                            Text(
                              '${(state.progress * 100).toInt()}%',
                              style: TextStyle(
                                color: txtColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Current stage message
                      if (state.message != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Text(
                            state.message!,
                            style: TextStyle(
                              color: txtColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 16),
                      // Linear progress bar
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: state.progress,
                            minHeight: 4,
                            valueColor: AlwaysStoppedAnimation<Color>(indColor),
                            backgroundColor: indColor.withValues(alpha: 0.2),
                          ),
                        ),
                      ),
                      // Stage list (optional)
                      if (showStageList && tracker.stages.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        _buildStageList(tracker.stages, state.currentStage, txtColor),
                      ],
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _buildStageList(
    List<ProgressStage> stages,
    String currentStage,
    Color textColor,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: stages.map((stage) {
        final isActive = stage.id == currentStage;
        final isCompleted = stages.indexOf(stage) <
            stages.indexWhere((s) => s.id == currentStage);

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 32),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Stage indicator
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? textColor
                      : isActive
                          ? textColor.withValues(alpha: 0.7)
                          : textColor.withValues(alpha: 0.3),
                ),
                child: isCompleted
                    ? Icon(
                        Icons.check,
                        size: 8,
                        color: Colors.black,
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              // Stage name
              Text(
                stage.name,
                style: TextStyle(
                  color: isActive || isCompleted
                      ? textColor
                      : textColor.withValues(alpha: 0.5),
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Simple progressive loader with just progress bar and message
class SimpleProgressiveLoader extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final String? message;
  final Color? indicatorColor;
  final Color? textColor;
  final Color? backgroundColor;
  final double opacity;

  const SimpleProgressiveLoader({
    super.key,
    required this.progress,
    this.message,
    this.indicatorColor,
    this.textColor,
    this.backgroundColor,
    this.opacity = 0.85,
  });

  @override
  Widget build(BuildContext context) {
    final txtColor = textColor ?? Colors.white;
    final bgColor = backgroundColor ?? Colors.black;

    return Container(
      color: bgColor.withValues(alpha: opacity),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Lottie loading animation
            const LottieLoadingWidget(
              width: 60,
              height: 60,
            ),
            const SizedBox(height: 20),
            // Message
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  message!,
                  style: TextStyle(
                    color: txtColor,
                    fontSize: 16,
                    decoration: TextDecoration.none,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 12),
            // Percentage
            Text(
              '${(progress * 100).toInt()}%',
              style: TextStyle(
                color: txtColor.withValues(alpha: 0.8),
                fontSize: 14,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

