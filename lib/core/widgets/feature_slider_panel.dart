// Assumptions:
// - Slider panel that appears above the edit feature row
// - Shows a label and a draggable slider
// - Slider is functional visually but performs no real edits
// - Animates in from below with fade
// - Default value is 0.5 (middle)

import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class FeatureSliderPanel extends StatefulWidget {
  final String label;
  final double initialValue;

  const FeatureSliderPanel({
    super.key,
    required this.label,
    this.initialValue = 0.5,
  });

  @override
  State<FeatureSliderPanel> createState() => _FeatureSliderPanelState();
}

class _FeatureSliderPanelState extends State<FeatureSliderPanel>
    with SingleTickerProviderStateMixin {
  late double _value;
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _value = widget.initialValue;
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.panel,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Slider(
                value: _value,
                onChanged: (newValue) {
                  setState(() {
                    _value = newValue;
                  });
                },
                activeColor: colors.accent,
                inactiveColor: colors.muted.withValues(alpha: 0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

