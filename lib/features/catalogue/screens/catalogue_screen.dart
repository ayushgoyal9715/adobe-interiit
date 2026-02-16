// Catalogue Screen
// - Top header with back button, "Catalogue" title, and save button
// - Large white canvas/preview area
// - Model image picker and garment image picker
// - Prompt input with template suggestions
// - Generate button
// - Advanced parameters (collapsible)
// - Bottom pill navigation

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/widgets/headers/editor_header.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/models/image_state.dart';
import '../../../core/services/catalogue_service.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/models/feature_state_cache.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../widgets/image_picker_section.dart';
import '../widgets/prompt_input.dart';
import '../widgets/parameter_controls.dart';

class CatalogueScreen extends StatefulWidget {
  final NavTab selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onBack;
  final ImageState imageState;

  const CatalogueScreen({
    super.key,
    required this.selectedTab,
    required this.imageState,
    this.onTabTap,
    this.onSearchTap,
    this.onBack,
  });

  @override
  State<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends State<CatalogueScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  final CatalogueService _catalogueService = CatalogueService();
  
  File? _modelImage;
  File? _garmentImage;
  String _prompt = "<MODEL> a person with fashion garment. <GARMENT> a garment. <TARGET> model with fashion garment";
  File? _generatedResult;
  bool _isGenerating = false;
  String? _errorMessage;
  
  // Advanced parameters
  int _height = 512;
  int _width = 384;
  double _guidanceScale = 3.5;
  int _numInferenceSteps = 30;
  int _seed = 0;
  String _showType = "follow spatial image";
  bool _showAdvancedParams = false;

  // Original image reference for long-press preview
  File? _originalImage;
  bool _isShowingOriginal = false;

  // Feature state management for save/cancel workflow
  final FeatureStateCache _featureStateCache = FeatureStateCache();
  File? _savedGeneratedResult; // Last saved generated image
  bool _isFeatureActive = false; // Whether catalogue feature is active
  bool _hasUnsavedChanges = false; // Track if current state differs from saved

  @override
  void initState() {
    super.initState();
    _originalImage = widget.imageState.selectedImage;
    // Auto-set model image from home screen selection if available
    if (widget.imageState.selectedImage != null) {
      _modelImage = widget.imageState.selectedImage;
    }
    // Activate feature when screen is shown
    _isFeatureActive = true;
    widget.imageState.addListener(_onImageStateChanged);
  }

  /// Get current parameters for catalogue feature
  Map<String, dynamic> _getCurrentFeatureParameters() {
    return {
      'modelImage': _modelImage?.path,
      'garmentImage': _garmentImage?.path,
      'prompt': _prompt,
      'height': _height,
      'width': _width,
      'guidanceScale': _guidanceScale,
      'numInferenceSteps': _numInferenceSteps,
      'seed': _seed,
      'showType': _showType,
    };
  }

  /// Save current feature state
  void _saveCurrentFeatureState() {
    final currentParams = _getCurrentFeatureParameters();
    final generatedImage = _generatedResult;

    // Save to cache
    _featureStateCache.saveState(
      featureName: 'Catalogue',
      processedImage: generatedImage,
      parameters: currentParams,
    );

    // Update saved image reference
    if (generatedImage != null) {
      _savedGeneratedResult = generatedImage;
    }

    // Mark as saved
    setState(() {
      _hasUnsavedChanges = false;
    });
  }

  /// Revert to saved state
  void _revertToSavedState() {
    final savedParams = _featureStateCache.loadState('Catalogue');
    if (savedParams != null) {
      // Restore parameters
      if (savedParams['modelImage'] != null) {
        _modelImage = File(savedParams['modelImage']);
      }
      if (savedParams['garmentImage'] != null) {
        _garmentImage = File(savedParams['garmentImage']);
      }
      _prompt = savedParams['prompt'] ?? _prompt;
      _height = savedParams['height'] ?? _height;
      _width = savedParams['width'] ?? _width;
      _guidanceScale = savedParams['guidanceScale'] ?? _guidanceScale;
      _numInferenceSteps = savedParams['numInferenceSteps'] ?? _numInferenceSteps;
      _seed = savedParams['seed'] ?? _seed;
      _showType = savedParams['showType'] ?? _showType;
    }

    // Restore image
    final savedImage = _featureStateCache.getSavedImage();
    if (savedImage != null && savedImage.existsSync()) {
      _generatedResult = savedImage;
      _savedGeneratedResult = savedImage;
      widget.imageState.setProcessedImage(savedImage);
    } else {
      // If no saved image, clear generated result
      _generatedResult = null;
      _savedGeneratedResult = null;
      widget.imageState.setProcessedImage(null);
    }

    setState(() {
      _hasUnsavedChanges = false;
    });
  }

  /// Check if there are unsaved changes
  bool _checkForUnsavedChanges() {
    final currentParams = _getCurrentFeatureParameters();
    final hasParamChanges = _featureStateCache.hasUnsavedChanges(
      featureName: 'Catalogue',
      currentParameters: currentParams,
    );

    // Check if generated image has changed
    final hasImageChanges = _generatedResult != _savedGeneratedResult;

    return hasParamChanges || hasImageChanges;
  }

  /// Handle feature cancel
  void _onFeatureCancel() {
    if (_checkForUnsavedChanges()) {
      _revertToSavedState();
    } else {
      // If no changes, just clear generated result
      setState(() {
        _generatedResult = null;
        _hasUnsavedChanges = false;
      });
      widget.imageState.setProcessedImage(null);
    }
    // Navigate back to editor screen
    widget.onBack?.call();
  }

  /// Handle feature save
  void _onFeatureSave() {
    _saveCurrentFeatureState();
  }

  void _onImageStateChanged() {
    if (widget.imageState.selectedImage != _originalImage) {
      setState(() {
        _originalImage = widget.imageState.selectedImage;
        _isShowingOriginal = false;
        // Update model image if selected image changes
        if (widget.imageState.selectedImage != null) {
          _modelImage = widget.imageState.selectedImage;
        } else {
          _modelImage = null;
        }
      });
    }
  }

  @override
  void dispose() {
    widget.imageState.removeListener(_onImageStateChanged);
    super.dispose();
  }

  Future<void> _pickModelImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (image != null) {
        setState(() {
          _modelImage = File(image.path);
          _errorMessage = null;
          _hasUnsavedChanges = _checkForUnsavedChanges();
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to pick model image: $e';
      });
    }
  }

  Future<void> _pickGarmentImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (image != null) {
        setState(() {
          _garmentImage = File(image.path);
          _errorMessage = null;
          _hasUnsavedChanges = _checkForUnsavedChanges();
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to pick garment image: $e';
      });
    }
  }

  Future<void> _generateCatalogue() async {
    if (_prompt.trim().isEmpty) {
      setState(() {
        _errorMessage = 'Prompt cannot be empty';
      });
      return;
    }

    // Use selectedImage from imageState as model if _modelImage is null
    final effectiveModelImage = _modelImage ?? widget.imageState.selectedImage;
    
    if (effectiveModelImage == null && _garmentImage == null) {
      setState(() {
        _errorMessage = 'Please select at least one image (model or garment)';
      });
      return;
    }

    setState(() {
      _isGenerating = true;
      _errorMessage = null;
    });

    try {
      final result = await _catalogueService.generateCatalogue(
        prompt: _prompt,
        modelImage: effectiveModelImage,
        garmentImage: _garmentImage,
        height: _height,
        width: _width,
        seed: _seed,
        guidanceScale: _guidanceScale,
        numInferenceSteps: _numInferenceSteps,
        showType: _showType,
      );

      setState(() {
        _generatedResult = result;
        _isGenerating = false;
        _hasUnsavedChanges = _checkForUnsavedChanges();
      });

      // Update image state with the result
      widget.imageState.setProcessedImage(result);
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to generate catalogue: $e';
        _isGenerating = false;
      });
    }
  }

  Future<void> _saveImage() async {
    if (_generatedResult == null) return;

    try {
      // Save with EXIF support (catalogue doesn't have edit state, so pass null)
      final result = await ExifSaveService.saveImageWithExif(
        imageFile: _generatedResult!,
        editState: null, // Catalogue doesn't have spatial edit state
        applyWatermark: true,
        imageState: widget.imageState,
      );
      
      if (mounted) {
        if (result['isSuccess'] == true) {
          SnackbarUtils.showSuccess(context, 'Image saved to gallery');
        } else {
          SnackbarUtils.showError(
            context,
            'Failed to save image: ${result['error'] ?? 'Unknown error'}',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Failed to save image: $e');
      }
    }
  }

  Widget _buildImagePreview() {
    final colors = Theme.of(context).extension<AppColors>()!;
    // Prioritize: saved generated result > generated result > manually picked model > selectedImage from state > garment
    final effectiveModelImage = _modelImage ?? widget.imageState.selectedImage;
    final imageToShow = _isShowingOriginal && _originalImage != null
        ? _originalImage!
        : (_savedGeneratedResult != null && _savedGeneratedResult!.existsSync()
            ? _savedGeneratedResult!
            : (_generatedResult ?? effectiveModelImage ?? _garmentImage));

    return GestureDetector(
      onLongPressStart: (_) {
        setState(() {
          _isShowingOriginal = true;
        });
      },
      onLongPressEnd: (_) {
        setState(() {
          _isShowingOriginal = false;
        });
      },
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
          child: _isShowingOriginal && _originalImage != null
              ? Image.file(
                  _originalImage!,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: double.infinity,
                      height: 300,
                      color: colors.panel,
                      child: Icon(
                        Icons.image,
                        size: 80,
                        color: colors.muted,
                      ),
                    );
                  },
                )
              : imageToShow != null
                  ? Image.file(
                      imageToShow,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          width: double.infinity,
                          height: 300,
                          color: colors.panel,
                          child: Icon(
                            Icons.image,
                            size: 80,
                            color: colors.muted,
                          ),
                        );
                      },
                    )
                  : Container(
                      width: double.infinity,
                      height: 300,
                      color: colors.panel,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.checkroom,
                            size: 80,
                            color: colors.muted,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Select images to get started',
                            style: TextStyle(
                              color: colors.muted,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    // Determine if we should show model image picker (only if no image from home screen)
    final shouldShowModelPicker = widget.imageState.selectedImage == null;
    final effectiveModelImage = _modelImage ?? widget.imageState.selectedImage;

    return EditorGradientBackground(
      child: SafeArea(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
          children: [
            // Header
            EditorHeader(
              imageState: widget.imageState,
              onSave: _onFeatureSave,
              onSaveToGallery: _saveImage,
              isSaveEnabled: true,
            ),
            // Image preview
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildImagePreview(),
                    // Image pickers - conditionally show model picker
                    CatalogueImagePickerSection(
                      modelImage: effectiveModelImage,
                      garmentImage: _garmentImage,
                      onPickModel: shouldShowModelPicker ? _pickModelImage : null,
                      onPickGarment: _pickGarmentImage,
                      showModelPicker: shouldShowModelPicker,
                    ),
                    const SizedBox(height: 16),
                    // Prompt input
                    CataloguePromptInput(
                      prompt: _prompt,
                      onPromptChanged: (value) {
                        setState(() {
                          _prompt = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    // Error message
                    if (_errorMessage != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(color: Colors.red[300], fontSize: 12),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    // Generate button
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isGenerating ? null : _generateCatalogue,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isGenerating
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : const Text(
                                  'Generate Image',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Advanced parameters
                    CatalogueParameterControls(
                      height: _height,
                      width: _width,
                      guidanceScale: _guidanceScale,
                      numInferenceSteps: _numInferenceSteps,
                      seed: _seed,
                      showType: _showType,
                      showAdvanced: _showAdvancedParams,
                      onShowAdvancedChanged: (value) {
                        setState(() {
                          _showAdvancedParams = value;
                        });
                      },
                      onHeightChanged: (value) {
                        setState(() {
                          _height = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                      onWidthChanged: (value) {
                        setState(() {
                          _width = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                      onGuidanceScaleChanged: (value) {
                        setState(() {
                          _guidanceScale = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                      onNumInferenceStepsChanged: (value) {
                        setState(() {
                          _numInferenceSteps = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                      onSeedChanged: (value) {
                        setState(() {
                          _seed = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                      onShowTypeChanged: (value) {
                        setState(() {
                          _showType = value;
                          _hasUnsavedChanges = _checkForUnsavedChanges();
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            // Bottom navigation (hidden when feature is active)
            if (!_isFeatureActive)
              BottomPillNav(
                selectedTab: widget.selectedTab,
                onTabTap: widget.onTabTap,
                onSearchTap: widget.onSearchTap,
              ),
            // Feature Action Bar (shown when feature is active)
            if (_isFeatureActive)
              FeatureActionBar(
                featureName: 'Catalogue',
                onSave: _onFeatureSave,
                onCancel: _onFeatureCancel,
                hasUnsavedChanges: _hasUnsavedChanges,
                isSaveEnabled: true,
              ),
          ],
        ),
        ),
      ),
    );
  }
}

