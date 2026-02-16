// Lighting mode content for Spatial Screen
// Handles lighting-specific options and logic

import 'package:flutter/material.dart';
import '../../widgets/spatial_edit_options_row.dart';
import '../../widgets/spatial_mode_nav.dart';
import '../../../../core/models/image_state.dart';
import '../../../../core/utils/depth_mask_applier.dart';
import '../../../../core/utils/snackbar_utils.dart';

class LightingContent extends StatefulWidget {
  final ImageState imageState;
  final Function(bool)? onProcessingStateChanged;
  final Function(String?)? onSelectedOptionChanged; // Callback to notify parent of selection change

  const LightingContent({
    super.key,
    required this.imageState,
    this.onProcessingStateChanged,
    this.onSelectedOptionChanged,
  });

  @override
  State<LightingContent> createState() => _LightingContentState();
}

class _LightingContentState extends State<LightingContent> {
  String? _selectedOption;
  bool _isProcessing = false;

  Future<void> _onOptionTap(String option) async {
    final newSelection = _selectedOption == option ? null : option;
    
    setState(() {
      _selectedOption = newSelection;
    });

    // Notify parent of selection change IMMEDIATELY (before async operations)
    widget.onSelectedOptionChanged?.call(newSelection);

    // Apply depth mask when option is selected
    if (newSelection == option && widget.imageState.selectedImage != null) {
      await _applyDepthMask(option);
    } else if (newSelection == null) {
      // Clear processed image when deselected
      widget.imageState.setProcessedImage(null);
    }
  }

  Future<void> _applyDepthMask(String feature) async {
    if (widget.imageState.selectedImage == null) return;

    setState(() {
      _isProcessing = true;
    });
    widget.onProcessingStateChanged?.call(true);

    try {
      final processedFile = await applyDepthMaskToImage(
        imageFile: widget.imageState.selectedImage!,
        feature: feature,
        mode: SpatialMode.lighting,
        sliderValue: 0.5, // Not used anymore, kept for backward compatibility
      );

      if (processedFile != null && mounted) {
        widget.imageState.setProcessedImage(processedFile);
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Error applying lighting mask: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        widget.onProcessingStateChanged?.call(false);
      }
    }
  }

  @override
  void didUpdateWidget(LightingContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // No zone-related updates needed
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Edit options row for lighting
        SpatialEditOptionsRow(
          mode: SpatialMode.lighting,
          selectedOption: _selectedOption,
          onOptionTap: _onOptionTap,
        ),
      ],
    );
  }

  // Expose processing state for parent
  bool get isProcessing => _isProcessing;
  
  // Expose selected option for parent
  String? get selectedOption => _selectedOption;
}

