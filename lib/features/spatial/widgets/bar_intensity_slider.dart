import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import '../../../core/theme/app_theme.dart';
import '../../../core/models/parameter_config.dart';

class BarIntensitySlider extends StatefulWidget {
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String label;
  final String Function(double)? valueFormatter;
  final Color? accentColor;
  final int barCount;
  
  // New parameters for parameter bubbles
  final List<ParameterConfig>? parameters;
  final String? selectedParameterId;
  final Function(String)? onParameterSelected;

  const BarIntensitySlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.label,
    this.valueFormatter,
    this.accentColor,
    this.barCount = 50,
    this.parameters,
    this.selectedParameterId,
    this.onParameterSelected,
  });

  @override
  State<BarIntensitySlider> createState() => _BarIntensitySliderState();
}

class _BarIntensitySliderState extends State<BarIntensitySlider>
    with SingleTickerProviderStateMixin {
  late double _currentValue;
  bool _isDragging = false;
  late ScrollController _scrollController;
  
  // Always use a 0-100 visual scale regardless of actual value range
  static const double _visualScaleMax = 100.0;
  static const double _visualScaleMin = 0.0;
  static const double _pixelsPerUnit = 8.0; // Consistent spacing for 0-100 scale
  
  // Convert actual value to visual scale (0-100)
  double _toVisualScale(double actualValue) {
    final valueRange = widget.max - widget.min;
    if (valueRange == 0) return _visualScaleMin;
    final clamped = actualValue.clamp(widget.min, widget.max);
    return _visualScaleMin + ((clamped - widget.min) / valueRange) * (_visualScaleMax - _visualScaleMin);
  }
  
  // Convert visual scale (0-100) to actual value with full precision
  double _toActualValue(double scaleValue) {
    final valueRange = widget.max - widget.min;
    if (valueRange == 0) return widget.min;
    final clampedScale = scaleValue.clamp(_visualScaleMin, _visualScaleMax);
    final normalized = (clampedScale - _visualScaleMin) / (_visualScaleMax - _visualScaleMin);
    // Return with full double precision - valueFormatter will handle display
    return widget.min + normalized * valueRange;
  }
  
  // Animation controller for inertia
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.value;
    _scrollController = ScrollController();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _animationController.addListener(() {
      final newValue = _animation.value;
      if (newValue != _currentValue) {
        _updateValue(newValue);
      }
    });
    // Scroll to center selected parameter after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToSelectedParameter();
    });
  }

  @override
  void didUpdateWidget(BarIntensitySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the parent updates the value externally (e.g. reset), update our internal state
    if (oldWidget.value != widget.value && !_isDragging) {
      _currentValue = widget.value;
    }
    // Scroll to center if selected parameter changed
    if (oldWidget.selectedParameterId != widget.selectedParameterId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToSelectedParameter();
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
  
  // Scroll to center the selected parameter button
  void _scrollToSelectedParameter() {
    if (widget.parameters == null || 
        widget.parameters!.isEmpty || 
        widget.selectedParameterId == null ||
        !_scrollController.hasClients) {
      return;
    }
    
    final selectedIndex = widget.parameters!.indexWhere(
      (p) => p.id == widget.selectedParameterId,
    );
    
    if (selectedIndex == -1) return;
    
    // Button dimensions from ParameterBubble
    // Inactive: 40px width, 6px margin on each side = 12px total margin
    // Active: 51px width, 6px margin on each side = 12px total margin
    const double inactiveButtonWidth = 40.0;
    const double activeButtonWidth = 51.0;
    const double buttonMargin = 6.0; // Horizontal margin on each side
    const double buttonSpacing = inactiveButtonWidth + (buttonMargin * 2); // 52px between button centers
    const double padding = 16.0; // ListView horizontal padding
    
    // Calculate the center position of the selected button
    // Start from padding, then add spacing for each button before it, then add half the selected button
    double buttonCenterX = padding;
    for (int i = 0; i < selectedIndex; i++) {
      buttonCenterX += buttonSpacing;
    }
    // Add half of selected button width to get its center
    buttonCenterX += activeButtonWidth / 2;
    
    // Calculate scroll position to center the selected button in the viewport
    final double viewportWidth = _scrollController.position.viewportDimension;
    final double scrollOffset = buttonCenterX - (viewportWidth / 2);
    
    // Animate scroll to center
    _scrollController.animateTo(
      scrollOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _updateValue(double newValue) {
    // Clamp value
    final clamped = newValue.clamp(widget.min, widget.max);
    
    if (clamped != _currentValue) {
      // Enhanced haptic feedback - provide feedback on major and minor ticks
      final currentScale = _toVisualScale(_currentValue);
      final newScale = _toVisualScale(clamped);
      
      // Major tick feedback (every 10 units) - stronger feedback
      if ((newScale / 10).floor() != (currentScale / 10).floor()) {
        HapticFeedback.mediumImpact();
      }
      // Minor tick feedback (every 5 units) - lighter feedback
      else if ((newScale / 5).floor() != (currentScale / 5).floor()) {
        HapticFeedback.selectionClick();
      }
      
      setState(() {
        _currentValue = clamped;
      });
      widget.onChanged(clamped);
    }
  }

  void _handleDragStart(DragStartDetails details) {
    setState(() {
      _isDragging = true;
    });
    _animationController.stop();
    HapticFeedback.lightImpact(); // Light feedback on start
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta ?? 0;
    // delta is pixels.
    // If I move finger left (-delta), I want value to INCREASE (scrolling to higher numbers).
    // Work in visual scale (0-100), then convert to actual value
    final currentScale = _toVisualScale(_currentValue);
    final scaleChange = -delta / _pixelsPerUnit;
    final newScale = (currentScale + scaleChange).clamp(_visualScaleMin, _visualScaleMax);
    final newActualValue = _toActualValue(newScale);
    _updateValue(newActualValue);
  }

  void _handleDragEnd(DragEndDetails details) {
    setState(() {
      _isDragging = false;
    });
    
    // Light haptic feedback on drag end
    HapticFeedback.selectionClick();
    
    // Add inertia - work in visual scale
    final velocityPixels = details.primaryVelocity ?? 0;
    // Velocity is pixels/second.
    // Convert to scale units/second (0-100 scale).
    // Swipe left (negative velocity) -> Value increases.
    final velocityScale = -velocityPixels / _pixelsPerUnit;
    
    if (velocityScale.abs() > 5.0) { // Threshold to trigger fling
      final currentScale = _toVisualScale(_currentValue);
      final distance = velocityScale * 0.3; // How far to throw
      final targetScale = (currentScale + distance).clamp(_visualScaleMin, _visualScaleMax);
      final target = _toActualValue(targetScale);
      
      _animation = Tween<double>(
        begin: _currentValue,
        end: target,
      ).animate(CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeOutCubic,
      ));
      
      _animationController.reset();
      _animationController.forward();
    }
  }

  // Get icon for parameter based on label/ID
  // Returns null for X, Y, Z parameters (they use text icons instead)
  IconData? _getIconForParameter(ParameterConfig config) {
    final label = config.label.toLowerCase();
    final id = config.id.toLowerCase();
    
    // Check for Light X, Y, Z parameters - return null to use text icon
    if (id == 'lightx' || id == 'lighty' || id == 'lightz') {
      return null;
    }
    
    if (label.contains('intensity')) return Icons.wb_sunny;
    if (label.contains('angle')) return Icons.rotate_right;
    if (label.contains('width') || label.contains('spread')) return Icons.width_wide;
    if (label.contains('depth') || label.contains('target')) return Icons.layers;
    if (label.contains('softness') || label.contains('blur')) return Icons.blur_on;
    if (label.contains('ambient') || label.contains('background')) return Icons.brightness_2;
    if (label.contains('falloff')) return Icons.trending_down;
    if (label.contains('x') || label.contains('y') || label.contains('z')) return Icons.place;
    return Icons.tune; // Default icon
  }
  
  // Get icon text for parameters that use text instead of icons (X, Y, Z)
  String? _getIconTextForParameter(ParameterConfig config) {
    final id = config.id.toLowerCase();
    if (id == 'lightx') return 'X';
    if (id == 'lighty') return 'Y';
    if (id == 'lightz') return 'Z';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    final defaultColors = AppColors(
      background: const Color(0xFF0B0B0B),
      panel: const Color(0xFF38383A),
      muted: const Color(0xFF9B9B9B),
      accent: const Color(0xFF2F82FF),
      text: const Color(0xFFF3F3F3),
      whiteBackground: Colors.white,
    );
    final appColors = colors ?? defaultColors;
    final accentColor = widget.accentColor ?? appColors.accent;

    // Get current parameter config
    final currentConfig = widget.parameters?.firstWhere(
      (p) => p.id == widget.selectedParameterId,
      orElse: () => ParameterConfig(
        id: widget.label,
        label: widget.label,
        min: widget.min,
        max: widget.max,
        getValue: () => widget.value,
        onChanged: widget.onChanged,
        valueFormatter: widget.valueFormatter,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Parameter name at top
        if (widget.parameters != null && widget.parameters!.isNotEmpty)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              currentConfig?.label ?? widget.label,
              key: ValueKey(widget.selectedParameterId ?? widget.label),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
                decoration: TextDecoration.none,
              ),
            ),
          )
        else
          Text(
            widget.label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.5,
              decoration: TextDecoration.none,
            ),
          ),
        
        const SizedBox(height: 7),
        
        // Parameter bubbles row
        if (widget.parameters != null && widget.parameters!.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView.builder(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: widget.parameters!.length,
              itemBuilder: (context, index) {
                final param = widget.parameters![index];
                final isSelected = param.id == widget.selectedParameterId;
                // Use current value if this is the selected parameter, otherwise use param's value
                final paramValue = isSelected ? _currentValue : param.getValue();
                
                return GestureDetector(
                  onTap: () {
                    widget.onParameterSelected?.call(param.id);
                  },
                  child: ParameterBubble(
                    isSelected: isSelected,
                    value: paramValue,
                    icon: _getIconForParameter(param),
                    iconText: _getIconTextForParameter(param),
                    valueFormatter: param.valueFormatter ?? widget.valueFormatter,
                    accentColor: accentColor,
                    min: param.min,
                    max: param.max,
                  ),
                );
              },
            ),
          )
        else
          // Single parameter bubble when no list provided
          ParameterBubble(
            isSelected: true,
            value: _currentValue,
            icon: Icons.tune,
            iconText: null,
            valueFormatter: widget.valueFormatter,
            accentColor: accentColor,
            min: widget.min,
            max: widget.max,
          ),
        
        const SizedBox(height: 2),
        
        // The Tape Slider (always uses 0-100 visual scale)
        SizedBox(
          height: 60,
          child: TapeSlider(
            value: _toVisualScale(_currentValue),
            min: _visualScaleMin,
            max: _visualScaleMax,
            accentColor: accentColor,
            pixelsPerUnit: _pixelsPerUnit,
            onDragStart: _handleDragStart,
            onDragUpdate: _handleDragUpdate,
            onDragEnd: _handleDragEnd,
          ),
        ),
      ],
    );
  }
}

// Parameter Bubble Widget
class ParameterBubble extends StatelessWidget {
  final bool isSelected;
  final double value;
  final IconData? icon;
  final String? iconText;
  final String Function(double)? valueFormatter;
  final Color accentColor;
  final double min;
  final double max;

  const ParameterBubble({
    super.key,
    required this.isSelected,
    required this.value,
    this.icon,
    this.iconText,
    this.valueFormatter,
    required this.accentColor,
    required this.min,
    required this.max,
  });
  
  // Format value for display - expand 0-1 ranges to 0-100 or show with decimals
  String _formatDisplayValue(double val) {
    // If custom formatter provided, use it
    if (valueFormatter != null) {
      return valueFormatter!(val);
    }
    
    // For 0-1 ranges, show as 0-100 (multiply by 100)
    final valueRange = max - min;
    if (valueRange <= 1.0 && min >= 0.0 && max <= 1.0) {
      return (val * 100).round().toString();
    }
    
    // For other ranges, show with appropriate precision
    if (valueRange <= 1.0) {
      // Small ranges: show 2 decimals
      return val.toStringAsFixed(2);
    } else if (valueRange <= 10.0) {
      // Medium ranges: show 1 decimal
      return val.toStringAsFixed(1);
    } else {
      // Large ranges: show as integer
      return val.round().toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final inactiveColor = const Color(0xFF2C2C2C); // Dark Grey
    final glowingShadow = BoxShadow(
      color: accentColor.withOpacity(0.6),
      blurRadius: 12,
      spreadRadius: 2,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      width: isSelected ? 51 : 40,
      height: isSelected ? 51 : 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? accentColor.withOpacity(0.2) : inactiveColor,
        border: Border.all(
          color: isSelected ? accentColor : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: isSelected ? [glowingShadow] : [],
      ),
      child: Center(
        child: isSelected
            ? Text(
                _formatDisplayValue(value),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  decoration: TextDecoration.none,
                ),
              )
            : iconText != null
                ? Text(
                    iconText!,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  )
                : Icon(
                    icon ?? Icons.tune,
                    color: Colors.white54,
                    size: 16,
                  ),
      ),
    );
  }
}

// Tape Slider Widget
class TapeSlider extends StatelessWidget {
  final double value;
  final double min;
  final double max;
  final Color accentColor;
  final double pixelsPerUnit;
  final Function(DragStartDetails)? onDragStart;
  final Function(DragUpdateDetails)? onDragUpdate;
  final Function(DragEndDetails)? onDragEnd;

  const TapeSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.accentColor,
    required this.pixelsPerUnit,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragStart: onDragStart,
      onHorizontalDragUpdate: onDragUpdate,
      onHorizontalDragEnd: onDragEnd,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. The Tape Painter
          SizedBox(
            width: double.infinity,
            height: 50,
            child: CustomPaint(
              painter: _TapePainter(
                value: value,
                min: min,
                max: max,
                pixelsPerUnit: pixelsPerUnit,
                majorTickInterval: 10,
                color: Colors.white54,
              ),
            ),
          ),
          
          // 2. The Center Indicator
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFC88DFF), // Lighter purple
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withOpacity(0.8),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Tape Painter
class _TapePainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final double pixelsPerUnit;
  final int majorTickInterval;
  final Color color;

  _TapePainter({
    required this.value,
    required this.min,
    required this.max,
    required this.pixelsPerUnit,
    required this.majorTickInterval,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    final double halfWidth = size.width / 2;
    
    // Determine which range of values is currently visible
    final double visibleValueRange = halfWidth / pixelsPerUnit;
    
    // We render a bit extra to prevent popping
    final double startValue = (value - visibleValueRange - 2).floorToDouble();
    final double endValue = (value + visibleValueRange + 2).ceilToDouble();
    
    for (double i = startValue; i <= endValue; i++) {
      if (i < min || i > max) continue;
      
      // Position relative to center
      final double dist = (i - value) * pixelsPerUnit;
      final double x = halfWidth + dist;
      
      // Opacity Calculation for Fade effect
      final double distFromCenter = dist.abs();
      final double maxDist = halfWidth;
      double opacity = 1.0 - (distFromCenter / maxDist);
      opacity = opacity.clamp(0.0, 1.0);
      
      // Non-linear fade for nicer look (keeps center brighter longer)
      opacity = math.pow(opacity, 1.5).toDouble();
      
      // Tick styling
      final bool isMajor = i % majorTickInterval == 0;
      final bool isMid = i % (majorTickInterval / 2) == 0;
      
      double height;
      if (isMajor) {
        height = 20.0;
        paint.color = Colors.white.withOpacity(opacity);
        paint.strokeWidth = 1.5;
      } else if (isMid) {
        height = 12.0;
        paint.color = Colors.white70.withOpacity(opacity);
        paint.strokeWidth = 1.0;
      } else {
        height = 8.0;
        paint.color = Colors.white30.withOpacity(opacity);
        paint.strokeWidth = 1.0;
      }
      
      // Draw tick
      final double startY = (size.height - height) / 2;
      canvas.drawLine(
        Offset(x, startY),
        Offset(x, startY + height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TapePainter oldDelegate) {
    return oldDelegate.value != value ||
           oldDelegate.min != min ||
           oldDelegate.max != max;
  }
}
