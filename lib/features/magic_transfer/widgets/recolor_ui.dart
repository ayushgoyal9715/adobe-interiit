// Recolor mode UI widget for Magic Transfer

import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/image_state.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../../../core/widgets/liquid_glass_widget.dart';
import '../screens/colourize_screen.dart';

class RecolorUI extends StatelessWidget {
  final ImageState imageState;
  final bool isColorizing;
  final String? colorizationError;
  final VoidCallback onColorize;
  final bool maskingEnabled;
  final List<List<bool>>? currentMask;
  final Function(bool) onMaskingEnabledChanged;
  final VoidCallback onMaskCleared;
  final RecolorMaskSubMode? maskSubMode;
  final Function(RecolorMaskSubMode)? onMaskSubModeChanged;

  const RecolorUI({
    super.key,
    required this.imageState,
    required this.isColorizing,
    this.colorizationError,
    required this.onColorize,
    required this.maskingEnabled,
    this.currentMask,
    required this.onMaskingEnabledChanged,
    required this.onMaskCleared,
    this.maskSubMode,
    this.onMaskSubModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Error message if any
          if (colorizationError != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      colorizationError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.red,
                            decoration: TextDecoration.none,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          // Object Selection row with buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Object Selection text on the left
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Object Selection',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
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
                  if (maskSubMode != null && onMaskSubModeChanged != null) ...[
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
                          RecolorMaskSubMode.mask,
                          Icons.touch_app,
                          colors,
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
                          RecolorMaskSubMode.paint,
                          Icons.brush,
                          colors,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
          if (maskSubMode != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                maskSubMode == RecolorMaskSubMode.paint
                    ? (currentMask != null
                        ? 'Mask active: Draw on image to modify, or clear to remove'
                        : 'Draw on the image above to create a mask')
                    : (currentMask != null
                        ? 'Mask active: Tap image to modify, or clear to remove'
                        : 'Tap on the image above to create a mask'),
                style: TextStyle(
                  color: const Color(0xFFC9C9D1), // Brighter for better visibility
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  decoration: TextDecoration.none,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 8),
          // Colourise button and Clear button (when mask exists)
          if (currentMask != null)
            Row(
              children: [
                // Clear button
                Expanded(
                  child: OutlinedButton(
                    onPressed: isColorizing ? null : onMaskCleared,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.muted,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: BorderSide(
                        color: colors.muted.withValues(alpha: 0.3),
                        width: 1,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.clear,
                          size: 18,
                          color: colors.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Clear',
                          style: TextStyle(
                            color: colors.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Colourise button
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: isColorizing || imageState.selectedImage == null
                        ? null
                        : onColorize,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: isColorizing
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              LottieLoadingWidget(
                                width: 20,
                                height: 20,
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Colourising...',
                                style: TextStyle(decoration: TextDecoration.none),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.auto_awesome, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Colourise',
                                style: TextStyle(decoration: TextDecoration.none),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            )
          else
            // Full-width Colourise button when no mask
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isColorizing || imageState.selectedImage == null
                    ? null
                    : onColorize,
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: isColorizing
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          LottieLoadingWidget(
                            width: 20,
                            height: 20,
                          ),
                          SizedBox(width: 12),
                          Text(
                            'Colourising...',
                            style: TextStyle(decoration: TextDecoration.none),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.auto_awesome, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Colourise',
                            style: TextStyle(decoration: TextDecoration.none),
                          ),
                        ],
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCircularModeButton(
    BuildContext context,
    RecolorMaskSubMode mode,
    IconData icon,
    AppColors colors,
  ) {
    final isSelected = maskSubMode == mode;

    return GestureDetector(
      onTap: () => onMaskSubModeChanged?.call(mode),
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

