import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Widget for selecting between setting target or light position
class SpotlightModeSelector extends StatelessWidget {
  final String? currentMode; // 'target' or 'light'
  final Function(String) onModeChanged;

  const SpotlightModeSelector({
    super.key,
    required this.currentMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final isTargetMode = currentMode == null || currentMode == 'target';

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildModeButton(
          context,
          colors,
          'Set Target',
          'target',
          isTargetMode,
        ),
        const SizedBox(width: 12),
        _buildModeButton(
          context,
          colors,
          'Set Light Position',
          'light',
          !isTargetMode,
        ),
      ],
    );
  }

  Widget _buildModeButton(
    BuildContext context,
    AppColors colors,
    String label,
    String mode,
    bool isSelected,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onModeChanged(mode),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? colors.accent : colors.panel,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? colors.accent
                  : colors.muted.withValues(alpha: 0.15),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                mode == 'target' ? Icons.location_on : Icons.light_mode,
                size: 18,
                color: isSelected ? Colors.white : colors.text,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isSelected ? Colors.white : colors.text,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}




