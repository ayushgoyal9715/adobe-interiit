// Magic Transfer Screen (Router)
// - Top header with undo/redo buttons, "Magic Transfer" title
// - Mode buttons (Scene, Recolor) for selecting sub-feature
// - Routes to SceneScreen or ColourizeScreen when mode is selected
// - Bottom pill navigation (lower row) with Spatial Edit, Magic Transfer (highlighted), Drag and Drop, and Search button

import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/widgets/headers/editor_header.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/widgets/image_canvas.dart';
import '../../../core/models/image_state.dart';
import '../../../core/services/exif_save_service.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../agent/widgets/agent_plan_stepper.dart';
import '../widgets/mode_buttons.dart';
import 'scene_screen.dart';
import 'colourize_screen.dart';

class MagicTransferScreen extends StatefulWidget {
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

  const MagicTransferScreen({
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
  State<MagicTransferScreen> createState() => _MagicTransferScreenState();
}

class _MagicTransferScreenState extends State<MagicTransferScreen> {
  String _selectedMode = 'Recolor'; // Scene, Recolor

  // Feature state management
  bool _isFeatureActive = false; // Whether feature is active
  bool _hasUnsavedChanges = false; // Track if current state differs from saved

  // Sub-screen navigation
  Widget? _activeSubScreen; // SceneScreen or ColourizeScreen when active

  // Original image reference for long-press preview
  File? _originalImage;
  bool _isShowingOriginal = false;

  void _applyAgentDefaults({bool shouldRebuild = false}) {
    if (!widget.isAgentMode) return;

    void updateState() {
      final params = widget.agentStepParams ?? const <String, dynamic>{};
      String? modeValue = (params['mode'] as String?)?.toLowerCase();
      
      // If mode not specified, use toolId to determine default
      if (modeValue == null) {
        if (widget.agentToolId == 'scene_transfer') {
          modeValue = 'scene_text'; // Default to scene_text for scene_transfer
        } else if (widget.agentToolId == 'recolor') {
          modeValue = 'recolor';
        }
      }
      
      if (modeValue != null) {
        _selectedMode = _titleCase(modeValue);
        // Navigate to sub-screen if mode is Scene or Recolor
        if (_selectedMode == 'Scene' || _selectedMode == 'Recolor') {
          _navigateToSubScreen(_selectedMode);
        }
      }
    }

    if (shouldRebuild && mounted) {
      setState(updateState);
    } else {
      updateState();
    }
  }

  String _titleCase(String? value) {
    if (value == null || value.isEmpty) {
      // Default based on toolId if available
      if (widget.agentToolId == 'scene_transfer') {
        return 'Scene';
      }
      return 'Recolor';
    }
    switch (value.toLowerCase()) {
      case 'scene':
      case 'scene_text':
      case 'scene_reference':
        return 'Scene';
      case 'recolor':
      default:
        return 'Recolor';
    }
  }

  @override
  void initState() {
    super.initState();
    _originalImage = widget.imageState.selectedImage;
    widget.imageState.addListener(_onImageStateChanged);
    _isFeatureActive = true;
    _applyAgentDefaults();
  }

  @override
  void dispose() {
    widget.imageState.removeListener(_onImageStateChanged);
    super.dispose();
  }

  void _onImageStateChanged() {
    if (widget.imageState.selectedImage != _originalImage) {
      setState(() {
        _originalImage = widget.imageState.selectedImage;
        _isShowingOriginal = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant MagicTransferScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAgentMode &&
        (oldWidget.agentStepParams != widget.agentStepParams ||
            oldWidget.isAgentMode != widget.isAgentMode)) {
      _applyAgentDefaults(shouldRebuild: true);
    }
  }

  /// Navigate to sub-screen based on selected mode
  void _navigateToSubScreen(String mode) {
    setState(() {
      _selectedMode = mode;
      _isFeatureActive = true;

      switch (mode) {
        case 'Scene':
          _activeSubScreen = SceneScreen(
            selectedTab: widget.selectedTab,
            imageState: widget.imageState,
            onTabTap: widget.onTabTap,
            onSearchTap: widget.onSearchTap,
            onBack: () {
              setState(() {
                _activeSubScreen = null;
                _hasUnsavedChanges = false;
              });
            },
            isAgentMode: widget.isAgentMode,
            agentStepParams: widget.agentStepParams,
            onAgentNext: widget.onAgentNext,
            onAgentSkip: widget.onAgentSkip,
            onAgentPrevious: widget.onAgentPrevious,
            onExitAgentMode: widget.onExitAgentMode,
            onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
          );
          break;
        case 'Recolor':
          _activeSubScreen = ColourizeScreen(
            selectedTab: widget.selectedTab,
            imageState: widget.imageState,
            onTabTap: widget.onTabTap,
            onSearchTap: widget.onSearchTap,
            onBack: () {
              setState(() {
                _activeSubScreen = null;
                _hasUnsavedChanges = false;
              });
            },
            isAgentMode: widget.isAgentMode,
            agentStepParams: widget.agentStepParams,
            onAgentNext: widget.onAgentNext,
            onAgentSkip: widget.onAgentSkip,
            onAgentPrevious: widget.onAgentPrevious,
            onExitAgentMode: widget.onExitAgentMode,
            onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
          );
          break;
        default:
          // Default to no sub-screen
          _activeSubScreen = null;
          break;
      }
    });
  }

  /// Handle feature cancel
  void _onFeatureCancel() {
    // Two-level navigation:
    // - If at sub-screen level, go back to main Magic Transfer level
    // - If at main level, go back to editor screen
    if (_activeSubScreen != null) {
      // Go back to main Magic Transfer level
      setState(() {
        _activeSubScreen = null;
        _hasUnsavedChanges = false;
      });
    } else {
      // Go back to editor screen
      setState(() {
        _isFeatureActive = false;
        _hasUnsavedChanges = false;
      });
      widget.onBack?.call();
    }
  }

  /// Handle feature save
  void _onFeatureSave() async {
    // Save is handled by sub-screens, but we can commit here if needed
    if (widget.imageState.processedImage != null) {
      widget.imageState.commitProcessedImageAsBase(clearHistory: true);
      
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
        editState: null, // Magic Transfer doesn't have spatial edit state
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    // Show sub-screen if active (Scene or Colourize)
    if (_activeSubScreen != null) {
      return _activeSubScreen!;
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
          // Main canvas area - show image even when no mode is selected
          Expanded(
            child: widget.imageState.selectedImage != null
                ? ImageCanvas(
                    imageState: widget.imageState,
                    originalImage: _originalImage,
                    isShowingOriginal: _isShowingOriginal,
                    isProcessing: false,
                    isCreatingMask: false,
                    onLongPressStart: () {
                      if (_originalImage != null) {
                        setState(() {
                          _isShowingOriginal = true;
                        });
                      }
                    },
                    onLongPressEnd: () {
                      setState(() {
                        _isShowingOriginal = false;
                      });
                    },
                  )
                : Center(
                    child: Text(
                      'Select a mode to begin',
                      style: TextStyle(
                        color: colors.muted,
                        fontSize: 16,
                      ),
                    ),
                  ),
          ),
          // Mode buttons (shown only at main level)
          ModeButtons(
            selectedMode: _selectedMode,
            onModeChanged: (mode) {
              _navigateToSubScreen(mode);
            },
          ),
          // Bottom pill navigation (hidden when feature is active)
          if (!_isFeatureActive && !widget.isAgentMode)
            BottomPillNav(
              selectedTab: widget.selectedTab,
              onTabTap: widget.onTabTap,
              onSearchTap: widget.onSearchTap,
            ),
          // Feature Action Bar (shown when feature is active at main level, but not in agent mode)
          if (_isFeatureActive &&
              _activeSubScreen == null &&
              !widget.isAgentMode)
            FeatureActionBar(
              featureName: 'Magic Transfer',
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
              isBusy: false,
            ),
        ],
      ),
      ),
    );
  }
}
