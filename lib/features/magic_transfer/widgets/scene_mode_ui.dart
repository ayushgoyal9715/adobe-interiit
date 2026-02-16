// Scene mode UI widget for Magic Transfer
// Handles text/reference input, masking controls, and transfer button

import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/image_state.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../../../core/widgets/image_display.dart';
import '../../../core/widgets/liquid_glass_widget.dart';
import 'mask_controls.dart';
import 'input_mode_toggle.dart';
import 'scene_prompt_input.dart';

class SceneModeUI extends StatelessWidget {
  final ImageState imageState;
  final String inputMode; // 'text' or 'reference'
  final TextEditingController promptController;
  final File? referenceImage;
  final bool isProcessing;
  final String? errorMessage;
  final bool maskingEnabled;
  final List<List<bool>>? currentMask;
  final String applyMode; // 'object' or 'background'
  final Function(String) onInputModeChanged;
  final Function(File?) onReferenceImageChanged;
  final VoidCallback onErrorDismiss;
  final Function(bool) onMaskingEnabledChanged;
  final VoidCallback onMaskCleared;
  final Function(String) onApplyModeChanged;
  final VoidCallback onTransfer;

  const SceneModeUI({
    super.key,
    required this.imageState,
    required this.inputMode,
    required this.promptController,
    this.referenceImage,
    required this.isProcessing,
    this.errorMessage,
    required this.maskingEnabled,
    this.currentMask,
    required this.applyMode,
    required this.onInputModeChanged,
    required this.onReferenceImageChanged,
    required this.onErrorDismiss,
    required this.onMaskingEnabledChanged,
    required this.onMaskCleared,
    required this.onApplyModeChanged,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = (screenWidth * 0.04).clamp(12.0, 16.0);
    final verticalPadding = (screenWidth * 0.02).clamp(6.0, 8.0);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Error message display
          if (errorMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.red.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      errorMessage!,
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 18,
                      color: Colors.red,
                    ),
                    onPressed: onErrorDismiss,
                  ),
                ],
              ),
            ),
          // Input mode toggle
          InputModeToggle(
            inputMode: inputMode,
            onModeChanged: onInputModeChanged,
          ),
          const SizedBox(height: 12),
          // Text prompt input (shown when text mode is selected)
          if (inputMode == 'text')
            ScenePromptInput(
              controller: promptController,
              enabled: !isProcessing && imageState.selectedImage != null,
              maskingEnabled: maskingEnabled,
              onMaskingToggled: onMaskingEnabledChanged,
              onConfirm: onTransfer,
            ),
          // Reference image picker and enable mask toggle (shown when reference mode is selected)
          if (inputMode == 'reference') ...[
            // Row with reference image picker button and enable mask toggle
            Row(
              children: [
                // Reference image picker button
                Expanded(
                  flex: 3,
                  child: _ReferenceImagePickerButton(
                    referenceImage: referenceImage,
                    isProcessing: isProcessing,
                    imageState: imageState,
                    onImageChanged: onReferenceImageChanged,
                  ),
                ),
                const SizedBox(width: 12),
                // Enable mask toggle button
                Expanded(
                  flex: 2,
                  child: _EnableMaskToggle(
                    maskingEnabled: maskingEnabled,
                    isProcessing: isProcessing,
                    onMaskingEnabledChanged: onMaskingEnabledChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Transfer button below the enable mask toggle
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (isProcessing ||
                        imageState.selectedImage == null ||
                        referenceImage == null)
                    ? null
                    : onTransfer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  disabledBackgroundColor: colors.muted.withValues(alpha: 0.3),
                ),
                child: isProcessing
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const LottieLoadingWidget(
                            width: 16,
                            height: 16,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Processing...',
                            style: TextStyle(decoration: TextDecoration.none),
                          ),
                        ],
                      )
                    : Text(
                        currentMask != null
                            ? (applyMode == 'object'
                                ? 'Transfer Scene (Object)'
                                : 'Transfer Scene (Background)')
                            : 'Transfer Scene',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.none,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            // Rest of masking controls (clear button, apply mode, etc.)
            MaskControls(
              maskingEnabled: maskingEnabled,
              currentMask: currentMask,
              applyMode: applyMode,
              onMaskingEnabledChanged: onMaskingEnabledChanged,
              onMaskCleared: onMaskCleared,
              onApplyModeChanged: onApplyModeChanged,
              showEnableToggle: false, // Hide the enable toggle since it's now in the row above
            ),
          ],
          const SizedBox(height: 16),
          // Object Selection section with circular buttons (only for text mode)
          if (inputMode == 'text')
            _ObjectSelectionButtons(
              maskingEnabled: maskingEnabled,
              isProcessing: isProcessing,
              hasText: promptController.text.trim().isNotEmpty,
              onMaskToggle: onMaskingEnabledChanged,
              onTransfer: onTransfer,
            ),
        ],
      ),
    );
  }
}

// Object Selection buttons widget
class _ObjectSelectionButtons extends StatelessWidget {
  final bool maskingEnabled;
  final bool isProcessing;
  final bool hasText;
  final Function(bool) onMaskToggle;
  final VoidCallback onTransfer;

  const _ObjectSelectionButtons({
    required this.maskingEnabled,
    required this.isProcessing,
    required this.hasText,
    required this.onMaskToggle,
    required this.onTransfer,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // "Object Selection" label on left, buttons on right
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // "Object Selection" text on the left
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Object Selection',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 14.0,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            // Mode buttons on the right - always visible
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Tap button with label above
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Tap',
                      style: TextStyle(
                        color: colors.muted,
                        fontSize: 11,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildCircularModeButton(
                      context,
                      'tap',
                      Icons.touch_app,
                      colors,
                      maskingEnabled,
                      () => onMaskToggle(!maskingEnabled),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                // Paint button with label above
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Paint',
                      style: TextStyle(
                        color: colors.muted,
                        fontSize: 11,
                        decoration: TextDecoration.none,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildCircularModeButton(
                      context,
                      'paint',
                      Icons.brush,
                      colors,
                      false,
                      null, // Paint mode not implemented yet
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCircularModeButton(
    BuildContext context,
    String mode,
    IconData icon,
    AppColors colors,
    bool isSelected,
    VoidCallback? onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? Colors.white.withOpacity(0.08)
                  : Colors.white.withOpacity(0.05),
              offset: const Offset(0, 0),
              blurRadius: 12,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              offset: const Offset(2, 2),
              blurRadius: 4,
            ),
          ],
        ),
        child: Stack(
          children: [
            LiquidGlassWidget(
              variant: isSelected
                  ? LiquidGlassVariant.activePill
                  : LiquidGlassVariant.standard,
              customBorderRadius: 100,
              width: 44,
              height: 44,
              glowColor: isSelected ? const ui.Color.fromARGB(80, 100, 80, 120) : null,
              customSettings: isSelected
                  ? LiquidGlassSettings(
                      thickness: 10,
                      blur: 65,
                      glassColor: const ui.Color.fromARGB(120, 0, 0, 0),
                      lightIntensity: 0.2,
                      saturation: 1.5,
                      refractiveIndex: 1.05,
                    )
                  : LiquidGlassSettings(
                      thickness: 10,
                      blur: 10,
                      glassColor: const ui.Color.fromARGB(80, 0, 0, 0),
                      lightIntensity: 0.05,
                      saturation: 1.0,
                      refractiveIndex: 1.05,
                    ),
              child: Container(),
            ),
            ClipOval(
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 1.5,
                    color: Colors.transparent,
                  ),
                  gradient: RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.2,
                    stops: const [0.0, 0.35, 0.6, 1.0],
                    colors: [
                      const ui.Color.fromARGB(255, 58, 58, 58).withOpacity(isSelected ? 0.6 : 0.45),
                      const ui.Color.fromARGB(255, 42, 42, 42).withOpacity(isSelected ? 0.3 : 0.2),
                      const ui.Color.fromARGB(255, 56, 56, 56).withOpacity(isSelected ? 0.12 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            ClipOval(
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
                    colors: [
                      Colors.white.withOpacity(isSelected ? 0.4 : 0.35),
                      Colors.white.withOpacity(isSelected ? 0.3 : 0.2),
                      Colors.white.withOpacity(isSelected ? 0.08 : 0.05),
                      Colors.white.withOpacity(isSelected ? 0.35 : 0.25),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: Icon(
                icon,
                color: Colors.white.withOpacity(1.0),
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Reference image picker button widget (extracted for row layout)
class _ReferenceImagePickerButton extends StatelessWidget {
  final File? referenceImage;
  final bool isProcessing;
  final ImageState imageState;
  final Function(File?) onImageChanged;
  final ImagePicker _imagePicker = ImagePicker();

  _ReferenceImagePickerButton({
    required this.referenceImage,
    required this.isProcessing,
    required this.imageState,
    required this.onImageChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Aesthetic color palette
    final Color accentStart = const Color(0xFF7F00FF); // Violet
    final Color accentEnd = const Color(0xFFE100FF); // Neon Pink

    Future<void> _pickReferenceImage() async {
      try {
        final XFile? pickedFile = await _imagePicker.pickImage(
          source: ImageSource.gallery,
        );

        if (pickedFile != null) {
          onImageChanged(File(pickedFile.path));
        }
      } catch (e) {
        print('[ReferenceImagePicker] Error picking image: $e');
      }
    }

    return Container(
      height: 70, // Taller for better touch target
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: const Color(0xFF2B2B36), // Dark background
        border: Border.all(color: Colors.white.withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isProcessing || imageState.selectedImage == null
              ? null
              : _pickReferenceImage,
          borderRadius: BorderRadius.circular(20),
          splashColor: accentStart.withOpacity(0.2),
          highlightColor: accentStart.withOpacity(0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Thumbnail with cross button (when reference image is selected)
                if (referenceImage != null) ...[
                  GestureDetector(
                    onTap: isProcessing
                        ? null
                        : () {
                            onImageChanged(null);
                          },
                    child: Container(
                      width: 50,
                      height: 50,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ImageDisplay(
                              imageFile: referenceImage!,
                              fit: BoxFit.cover,
                            ),
                          ),
                          // Cross button overlay
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: isProcessing
                                  ? null
                                  : () {
                                      onImageChanged(null);
                                    },
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                // Icon
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [accentStart, accentEnd],
                  ).createShader(bounds),
                  child: const Icon(
                    Icons.add_photo_alternate_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 10),
                // Text
                Flexible(
                  child: Text(
                    referenceImage != null ? 'Change Reference' : 'Select Reference',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Enable mask toggle button widget (acts as checkbox - whole card is tappable)
class _EnableMaskToggle extends StatelessWidget {
  final bool maskingEnabled;
  final bool isProcessing;
  final Function(bool) onMaskingEnabledChanged;

  const _EnableMaskToggle({
    required this.maskingEnabled,
    required this.isProcessing,
    required this.onMaskingEnabledChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Aesthetic color palette
    final Color bgCard = const Color(0xFF1E1E26); // Card background
    final Color activeColor = const Color(0xFFE100FF); // Neon Pink

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isProcessing
            ? null
            : () => onMaskingEnabledChanged(!maskingEnabled),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: bgCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  "Enable\nMask",
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.8,
                child: Switch(
                  value: maskingEnabled,
                  activeColor: Colors.white,
                  activeTrackColor: activeColor,
                  inactiveThumbColor: Colors.white54,
                  inactiveTrackColor: Colors.black26,
                  trackOutlineColor: MaterialStateProperty.all(Colors.transparent),
                  onChanged: isProcessing ? null : onMaskingEnabledChanged,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Reference image preview widget
class _ReferenceImagePreview extends StatelessWidget {
  final File referenceImage;
  final bool isProcessing;
  final Function(File?) onImageChanged;

  const _ReferenceImagePreview({
    required this.referenceImage,
    required this.isProcessing,
    required this.onImageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.muted.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          // Show reference image preview
          Container(
            height: 150,
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: colors.muted.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ImageDisplay(
                imageFile: referenceImage,
                fit: BoxFit.cover,
              ),
            ),
          ),
          // Clear button
          Padding(
            padding: const EdgeInsets.only(
              left: 8,
              right: 8,
              bottom: 8,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: isProcessing
                      ? null
                      : () {
                          onImageChanged(null);
                        },
                  icon: Icon(
                    Icons.clear,
                    size: 16,
                    color: const Color(0xFFC9C9D1),
                  ),
                  label: Text(
                    'Clear',
                    style: TextStyle(
                      color: const Color(0xFFC9C9D1),
                      fontSize: 12,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
