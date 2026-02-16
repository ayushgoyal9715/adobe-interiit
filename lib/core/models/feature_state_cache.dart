/// Cache for storing saved feature states (processed images and parameters)
import 'dart:io';

class FeatureStateCache {
  /// Saved processed image for the feature
  File? savedProcessedImage;
  
  /// Saved parameter states per feature (featureName -> parameters)
  final Map<String, Map<String, dynamic>> savedParameters;
  
  /// Last saved timestamp
  DateTime? lastSaved;
  
  /// Currently active feature name
  String? activeFeatureName;

  FeatureStateCache({
    this.savedProcessedImage,
    Map<String, Map<String, dynamic>>? savedParameters,
    this.lastSaved,
    this.activeFeatureName,
  }) : savedParameters = savedParameters ?? {};

  /// Save state for a specific feature
  void saveState({
    required String featureName,
    File? processedImage,
    Map<String, dynamic>? parameters,
  }) {
    activeFeatureName = featureName;
    if (processedImage != null) {
      savedProcessedImage = processedImage;
    }
    if (parameters != null) {
      savedParameters[featureName] = Map<String, dynamic>.from(parameters);
    }
    lastSaved = DateTime.now();
  }

  /// Load saved state for a specific feature
  Map<String, dynamic>? loadState(String featureName) {
    return savedParameters[featureName];
  }

  /// Check if there's a saved state for a feature
  bool hasSavedState(String featureName) {
    return savedParameters.containsKey(featureName);
  }

  /// Clear saved state for a feature
  void clearState(String featureName) {
    savedParameters.remove(featureName);
    if (activeFeatureName == featureName) {
      activeFeatureName = null;
      savedProcessedImage = null;
    }
  }

  /// Clear all saved states
  void clearAll() {
    savedParameters.clear();
    savedProcessedImage = null;
    activeFeatureName = null;
    lastSaved = null;
  }

  /// Check if current parameters differ from saved parameters
  bool hasUnsavedChanges({
    required String featureName,
    required Map<String, dynamic> currentParameters,
  }) {
    final saved = savedParameters[featureName];
    if (saved == null) {
      // No saved state means there are changes if current has any values
      return currentParameters.isNotEmpty;
    }

    // Compare current with saved
    if (currentParameters.length != saved.length) {
      return true;
    }

    for (final key in currentParameters.keys) {
      final currentValue = currentParameters[key];
      final savedValue = saved[key];
      
      // Handle different types
      if (currentValue is double && savedValue is double) {
        if ((currentValue - savedValue).abs() > 0.001) {
          return true;
        }
      } else if (currentValue != savedValue) {
        return true;
      }
    }

    return false;
  }

  /// Get saved processed image
  File? getSavedImage() {
    return savedProcessedImage;
  }
}


