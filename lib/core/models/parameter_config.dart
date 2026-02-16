/// Configuration for a single parameter that can be adjusted with a slider
class ParameterConfig {
  /// Unique identifier for the parameter (e.g., 'coneAngle', 'intensity')
  final String id;
  
  /// Display label for the parameter (e.g., 'Cone Angle', 'Intensity')
  final String label;
  
  /// Minimum value for the parameter
  final double min;
  
  /// Maximum value for the parameter
  final double max;
  
  /// Function to get the current value of this parameter from state
  final double Function() getValue;
  
  /// Function to update the value of this parameter in state
  final void Function(double) onChanged;
  
  /// Optional function to format the display value (e.g., add '%', '°', etc.)
  final String Function(double)? valueFormatter;
  
  /// Optional tooltip or description for the parameter
  final String? tooltip;

  const ParameterConfig({
    required this.id,
    required this.label,
    required this.min,
    required this.max,
    required this.getValue,
    required this.onChanged,
    this.valueFormatter,
    this.tooltip,
  });

  /// Format the value for display
  String formatValue(double value) {
    if (valueFormatter != null) {
      return valueFormatter!(value);
    }
    // Default formatting
    if (max <= 1.0 && min >= 0.0) {
      return '${(value * 100).toStringAsFixed(0)}%';
    } else if (max <= 20.0 && min >= 0.0) {
      return value.toStringAsFixed(1);
    } else {
      return value.toStringAsFixed(2);
    }
  }
}


