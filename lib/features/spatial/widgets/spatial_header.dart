// Assumptions:
// - Header with undo/redo buttons on left
// - Title "Spatial Edit" with subtitle (Lighting/Focus) in center
// - Menu and checkmark button on right
// - Uses app theme colors

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class SpatialHeader extends StatelessWidget {
  final String subtitle;
  final VoidCallback? onUndo;
  final VoidCallback? onRedo;
  final VoidCallback? onMenuTap;
  final VoidCallback? onCheckTap;

  const SpatialHeader({
    super.key,
    required this.subtitle,
    this.onUndo,
    this.onRedo,
    this.onMenuTap,
    this.onCheckTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Undo/Redo buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIconButton(
                context,
                Icons.undo,
                onUndo,
                colors,
              ),
              const SizedBox(width: 8),
              _buildIconButton(
                context,
                Icons.redo,
                onRedo,
                colors,
              ),
            ],
          ),
          // Title and subtitle
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Spatial Edit',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.muted,
                        ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          // Menu and checkmark
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIconButton(
                context,
                Icons.more_vert,
                onMenuTap,
                colors,
              ),
              const SizedBox(width: 8),
              _buildCheckButton(context, colors),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(
    BuildContext context,
    IconData icon,
    VoidCallback? onTap,
    AppColors colors,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Icon(
            icon,
            size: 20,
            color: colors.text,
          ),
        ),
      ),
    );
  }

  Widget _buildCheckButton(BuildContext context, AppColors colors) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onCheckTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colors.accent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.check,
            size: 20,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

