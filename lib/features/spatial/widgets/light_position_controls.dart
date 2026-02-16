import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Widget for controlling light source position (X, Y, Z)
class LightPositionControls extends StatelessWidget {
  final double lightX;
  final double lightY;
  final double lightZ;
  final Function(double) onLightXChanged;
  final Function(double) onLightYChanged;
  final Function(double) onLightZChanged;
  final VoidCallback? onTapToSet;

  const LightPositionControls({
    super.key,
    required this.lightX,
    required this.lightY,
    required this.lightZ,
    required this.onLightXChanged,
    required this.onLightYChanged,
    required this.onLightZChanged,
    this.onTapToSet,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Light Position',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (onTapToSet != null)
              TextButton.icon(
                onPressed: onTapToSet,
                icon: Icon(Icons.touch_app, size: 16, color: colors.accent),
                label: Text(
                  'Tap to Set',
                  style: TextStyle(color: colors.accent, fontSize: 12),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        _buildSlider(
          context,
          colors,
          'X',
          lightX,
          onLightXChanged,
          0.0,
          1.0,
        ),
        const SizedBox(height: 4),
        _buildSlider(
          context,
          colors,
          'Y',
          lightY,
          onLightYChanged,
          0.0,
          1.0,
        ),
        const SizedBox(height: 4),
        _buildSlider(
          context,
          colors,
          'Z (Depth)',
          lightZ,
          onLightZChanged,
          0.0,
          1.0,
        ),
      ],
    );
  }

  Widget _buildSlider(
    BuildContext context,
    AppColors colors,
    String label,
    double value,
    Function(double) onChanged,
    double min,
    double max,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.muted,
                  fontSize: 12,
                ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: colors.accent,
              inactiveTrackColor: colors.muted.withValues(alpha: 0.2),
              thumbColor: colors.accent,
              overlayColor: colors.accent.withValues(alpha: 0.1),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              trackHeight: 2,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text(
            '${(value * 100).toStringAsFixed(0)}%',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}




