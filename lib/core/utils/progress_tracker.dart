// Progress tracking utilities for multi-step operations
// Provides state management for progressive loading indicators

import 'dart:async';

/// Progress stage information
class ProgressStage {
  final String id;
  final String name;
  final double startProgress; // 0.0 to 1.0
  final double endProgress; // 0.0 to 1.0

  const ProgressStage({
    required this.id,
    required this.name,
    required this.startProgress,
    required this.endProgress,
  });
}

/// Progress state for tracking multi-step operations
class ProgressState {
  final String currentStage;
  final double progress; // 0.0 to 1.0
  final String? message;
  final DateTime? startTime;
  final DateTime? lastUpdateTime;

  ProgressState({
    required this.currentStage,
    required this.progress,
    this.message,
    this.startTime,
    this.lastUpdateTime,
  });

  ProgressState copyWith({
    String? currentStage,
    double? progress,
    String? message,
    DateTime? startTime,
    DateTime? lastUpdateTime,
  }) {
    return ProgressState(
      currentStage: currentStage ?? this.currentStage,
      progress: progress ?? this.progress,
      message: message ?? this.message,
      startTime: startTime ?? this.startTime,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    );
  }
}

/// Progress tracker for multi-step operations
class ProgressTracker {
  final List<ProgressStage> stages;
  final StreamController<ProgressState> _controller = StreamController<ProgressState>.broadcast();
  ProgressState _currentState = ProgressState(
    currentStage: 'idle',
    progress: 0.0,
  );

  ProgressTracker({required this.stages});

  /// Stream of progress updates
  Stream<ProgressState> get stream => _controller.stream;

  /// Current progress state
  ProgressState get currentState => _currentState;

  /// Start tracking progress
  void start() {
    _currentState = ProgressState(
      currentStage: stages.isNotEmpty ? stages.first.id : 'idle',
      progress: 0.0,
      startTime: DateTime.now(),
      lastUpdateTime: DateTime.now(),
    );
    _controller.add(_currentState);
  }

  /// Update progress for a specific stage
  void updateStage(String stageId, double stageProgress, {String? message}) {
    final stage = stages.firstWhere(
      (s) => s.id == stageId,
      orElse: () => stages.first,
    );

    // Calculate overall progress
    final stageRange = stage.endProgress - stage.startProgress;
    final overallProgress = stage.startProgress + (stageProgress * stageRange);

    _currentState = _currentState.copyWith(
      currentStage: stageId,
      progress: overallProgress.clamp(0.0, 1.0),
      message: message ?? stage.name,
      lastUpdateTime: DateTime.now(),
    );

    _controller.add(_currentState);
  }

  /// Complete a stage and move to next
  void completeStage(String stageId, {String? nextStageId}) {
    final stage = stages.firstWhere(
      (s) => s.id == stageId,
      orElse: () => stages.last,
    );

    _currentState = _currentState.copyWith(
      currentStage: stageId,
      progress: stage.endProgress,
      lastUpdateTime: DateTime.now(),
    );

    _controller.add(_currentState);

    // Move to next stage if provided
    if (nextStageId != null) {
      final nextStage = stages.firstWhere(
        (s) => s.id == nextStageId,
        orElse: () => stages.last,
      );
      _currentState = _currentState.copyWith(
        currentStage: nextStageId,
        progress: nextStage.startProgress,
        message: nextStage.name,
        lastUpdateTime: DateTime.now(),
      );
      _controller.add(_currentState);
    }
  }

  /// Complete all stages
  void complete() {
    _currentState = _currentState.copyWith(
      currentStage: stages.isNotEmpty ? stages.last.id : 'complete',
      progress: 1.0,
      message: 'Complete',
      lastUpdateTime: DateTime.now(),
    );
    _controller.add(_currentState);
  }

  /// Reset progress tracker
  void reset() {
    _currentState = ProgressState(
      currentStage: 'idle',
      progress: 0.0,
    );
    _controller.add(_currentState);
  }

  /// Dispose resources
  void dispose() {
    _controller.close();
  }
}

/// Predefined progress stages for common operations
class ProgressStages {
  /// Stages for depth estimation
  static const List<ProgressStage> depthEstimation = [
    ProgressStage(id: 'initializing', name: 'Initializing...', startProgress: 0.0, endProgress: 0.1),
    ProgressStage(id: 'loading_model', name: 'Loading model...', startProgress: 0.1, endProgress: 0.2),
    ProgressStage(id: 'loading_image', name: 'Loading image...', startProgress: 0.2, endProgress: 0.3),
    ProgressStage(id: 'preprocessing', name: 'Preprocessing...', startProgress: 0.3, endProgress: 0.4),
    ProgressStage(id: 'inference', name: 'Running inference...', startProgress: 0.4, endProgress: 0.7),
    ProgressStage(id: 'postprocessing', name: 'Processing results...', startProgress: 0.7, endProgress: 0.9),
    ProgressStage(id: 'complete', name: 'Complete', startProgress: 0.9, endProgress: 1.0),
  ];

  /// Stages for SAM segmentation
  static const List<ProgressStage> samSegmentation = [
    ProgressStage(id: 'initializing', name: 'Initializing...', startProgress: 0.0, endProgress: 0.1),
    ProgressStage(id: 'loading_encoder', name: 'Loading encoder...', startProgress: 0.1, endProgress: 0.2),
    ProgressStage(id: 'loading_decoder', name: 'Loading decoder...', startProgress: 0.2, endProgress: 0.3),
    ProgressStage(id: 'loading_image', name: 'Loading image...', startProgress: 0.3, endProgress: 0.4),
    ProgressStage(id: 'preprocessing', name: 'Preprocessing...', startProgress: 0.4, endProgress: 0.5),
    ProgressStage(id: 'encoding', name: 'Encoding image...', startProgress: 0.5, endProgress: 0.7),
    ProgressStage(id: 'decoding', name: 'Generating mask...', startProgress: 0.7, endProgress: 0.9),
    ProgressStage(id: 'postprocessing', name: 'Processing mask...', startProgress: 0.9, endProgress: 1.0),
  ];

  /// Stages for image processing
  static const List<ProgressStage> imageProcessing = [
    ProgressStage(id: 'loading', name: 'Loading image data...', startProgress: 0.0, endProgress: 0.1),
    ProgressStage(id: 'processing', name: 'Applying effects...', startProgress: 0.1, endProgress: 0.8),
    ProgressStage(id: 'encoding', name: 'Encoding result...', startProgress: 0.8, endProgress: 0.95),
    ProgressStage(id: 'complete', name: 'Complete', startProgress: 0.95, endProgress: 1.0),
  ];
}

