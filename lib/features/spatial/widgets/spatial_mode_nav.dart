// Assumptions:
// - Bottom navigation with star icon on left
// - Two pill buttons for Lighting and Remove modes
// - Search icon on right
// - Active mode highlighted with white background and blue text
// - Uses app theme colors

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

enum SpatialMode {
  lighting,
  remove,
  move,
}

class SpatialModeNav extends StatelessWidget {
  final SpatialMode selectedMode;
  final Function(SpatialMode)? onModeChanged;
  final VoidCallback? onStarTap;
  final VoidCallback? onSearchTap;

  const SpatialModeNav({
    super.key,
    required this.selectedMode,
    this.onModeChanged,
    this.onStarTap,
    this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Star button
          _buildCircularButton(
            context,
            Icons.star,
            colors.accent,
            onStarTap,
          ),
          // Mode switcher pills
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.panel,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildModePill(
                  context,
                  'Lighting',
                  SpatialMode.lighting,
                  colors,
                ),
                const SizedBox(width: 4),
                _buildModePill(
                  context,
                  'Remove',
                  SpatialMode.remove,
                  colors,
                ),
              ],
            ),
          ),
          // Search button
          _buildCircularButton(
            context,
            Icons.search,
            colors.muted,
            onSearchTap,
          ),
        ],
      ),
    );
  }

  Widget _buildModePill(
    BuildContext context,
    String label,
    SpatialMode mode,
    AppColors colors,
  ) {
    final isSelected = selectedMode == mode;

    return GestureDetector(
      onTap: () => onModeChanged?.call(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.star,
              size: 16,
              color: isSelected ? colors.accent : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: isSelected ? colors.accent : Colors.white,
                    decoration: TextDecoration.none,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircularButton(
    BuildContext context,
    IconData icon,
    Color iconColor,
    VoidCallback? onTap,
  ) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: colors.panel,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: iconColor,
          ),
        ),
      ),
    );
  }
}

