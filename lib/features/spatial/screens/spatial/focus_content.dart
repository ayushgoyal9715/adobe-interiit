// Focus mode content for Spatial Screen
// Handles focus-specific options and logic

import 'package:flutter/material.dart';
import '../../widgets/spatial_edit_options_row.dart';
import '../../widgets/spatial_mode_nav.dart';
import '../../../../core/models/image_state.dart';
import '../../../../core/utils/depth_mask_applier.dart';
import '../../../../core/utils/snackbar_utils.dart';

class FocusContent extends StatefulWidget {
  final ImageState imageState;
  final double sliderValue;
  final Function(double) onSliderChanged;
  final Function(bool)? onProcessingStateChanged;

  const FocusContent({
    super.key,
    required this.imageState,
    required this.sliderValue,
    required this.onSliderChanged,
    this.onProcessingStateChanged,
  });

  @override
  State<FocusContent> createState() => _FocusContentState();
}

class _FocusContentState extends State<FocusContent> {
  String? _selectedOption;
  bool _isProcessing = false;

  Future<void> _onOptionTap(String option) async {
    setState(() {
      _selectedOption = _selectedOption == option ? null : option;
    });

    // Apply depth mask when option is selected
    if (_selectedOption == option && widget.imageState.selectedImage != null) {
      await _applyDepthMask(option);
    } else if (_selectedOption == null) {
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
        sliderValue: widget.sliderValue,
      );

      if (processedFile != null && mounted) {
        widget.imageState.setProcessedImage(processedFile);
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Error applying focus mask: $e');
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
  void didUpdateWidget(FocusContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reapply mask if slider changed and option is selected
    if (oldWidget.sliderValue != widget.sliderValue && 
        _selectedOption != null && 
        widget.imageState.selectedImage != null) {
      _applyDepthMask(_selectedOption!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Edit options row for focus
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

