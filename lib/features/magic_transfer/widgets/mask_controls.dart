// Masking controls widget for Scene mode

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class MaskControls extends StatelessWidget {
  final bool maskingEnabled;
  final List<List<bool>>? currentMask;
  final String applyMode; // 'object' or 'background'
  final Function(bool) onMaskingEnabledChanged;
  final VoidCallback onMaskCleared;
  final Function(String) onApplyModeChanged;
  final bool showEnableToggle; // Whether to show the enable toggle

  const MaskControls({
    super.key,
    required this.maskingEnabled,
    this.currentMask,
    required this.applyMode,
    required this.onMaskingEnabledChanged,
    required this.onMaskCleared,
    required this.onApplyModeChanged,
    this.showEnableToggle = true, // Default to true for backward compatibility
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Enable masking toggle (only show if showEnableToggle is true)
        if (showEnableToggle) ...[
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: maskingEnabled
                        ? colors.accent.withValues(alpha: 0.2)
                        : colors.panel,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: maskingEnabled
                          ? colors.accent
                          : colors.muted.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => onMaskingEnabledChanged(!maskingEnabled),
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: maskingEnabled
                                ? colors.accent
                                : Colors.transparent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: maskingEnabled
                                  ? colors.accent
                                  : colors.muted,
                              width: 2,
                            ),
                          ),
                          child: maskingEnabled
                              ? Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Enable Masking',
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 12,
                            fontWeight: maskingEnabled
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Clear mask button (only show if mask exists)
              if (currentMask != null)
                Container(
                  decoration: BoxDecoration(
                    color: colors.panel,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colors.muted.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onMaskCleared,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.clear,
                              size: 16,
                              color: const Color(0xFFC9C9D1), // Brighter for better visibility
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Clear',
                              style: TextStyle(
                                color: const Color(0xFFC9C9D1), // Brighter for better visibility
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ] else ...[
          // Clear mask button (only show if mask exists and enable toggle is hidden)
          if (currentMask != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: colors.panel,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colors.muted.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onMaskCleared,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.clear,
                              size: 16,
                              color: const Color(0xFFC9C9D1), // Brighter for better visibility
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Clear',
                              style: TextStyle(
                                color: const Color(0xFFC9C9D1), // Brighter for better visibility
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
        // Apply mode selection (only show when mask exists)
        if (currentMask != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => onApplyModeChanged('object'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: applyMode == 'object'
                            ? colors.accent.withValues(alpha: 0.2)
                            : colors.panel,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: applyMode == 'object'
                              ? colors.accent
                              : colors.muted.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.crop_square,
                            size: 16,
                            color: applyMode == 'object'
                                ? colors.accent
                                : const Color(0xFFC9C9D1), // Brighter for better visibility
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Apply on Object',
                            style: TextStyle(
                              color: applyMode == 'object'
                                  ? colors.accent
                                  : const Color(0xFFC9C9D1), // Brighter for better visibility
                              fontSize: 12,
                              fontWeight: applyMode == 'object'
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => onApplyModeChanged('background'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: applyMode == 'background'
                            ? colors.accent.withValues(alpha: 0.2)
                            : colors.panel,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: applyMode == 'background'
                              ? colors.accent
                              : colors.muted.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.landscape,
                            size: 16,
                            color: applyMode == 'background'
                                ? colors.accent
                                : const Color(0xFFC9C9D1), // Brighter for better visibility
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Apply on Background',
                            style: TextStyle(
                              color: applyMode == 'background'
                                  ? colors.accent
                                  : const Color(0xFFC9C9D1), // Brighter for better visibility
                              fontSize: 12,
                              fontWeight: applyMode == 'background'
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (maskingEnabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                currentMask != null
                    ? 'Mask active: Tap image to modify, or clear to remove'
                    : 'Tap on the image above to create a mask',
                style: TextStyle(
                  color: const Color(0xFFC9C9D1), // Brighter for better visibility
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ),
      ],
    );
  }
}

