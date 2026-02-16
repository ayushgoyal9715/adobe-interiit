// Assumptions:
// - Horizontal slider with gray track and circular thumb
// - Default value in middle (0.5)
// - Callback for value changes
// - Uses app theme colors

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class SpatialSlider extends StatefulWidget {
  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;

  const SpatialSlider({
    super.key,
    this.value = 0.5,
    this.onChanged,
    this.min = 0.0,
    this.max = 1.0,
  });

  @override
  State<SpatialSlider> createState() => _SpatialSliderState();
}

class _SpatialSliderState extends State<SpatialSlider> {
  late double _currentValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.value;
  }

  @override
  void didUpdateWidget(SpatialSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _currentValue = widget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: colors.panel,
          inactiveTrackColor: colors.panel,
          thumbColor: colors.panel,
          overlayColor: colors.accent.withValues(alpha: 0.1),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          trackHeight: 2,
        ),
        child: Slider(
          value: _currentValue,
          min: widget.min,
          max: widget.max,
          onChanged: (value) {
            setState(() {
              _currentValue = value;
            });
            widget.onChanged?.call(value);
          },
        ),
      ),
    );
  }
}

