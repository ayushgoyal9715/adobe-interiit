// Lighting sliders widget for Spatial Edit
// Handles Tunnel, Spot, and Zone lighting sliders
// Uses single dynamic slider with parameter selection buttons

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/parameter_config.dart';
import 'spatial_mode_nav.dart';
import 'bar_intensity_slider.dart';

class LightingSliders extends StatefulWidget {
  final String? selectedLightingOption;
  final SpatialMode currentMode;
  
  // Tunnel lighting parameters
  final double tunnelTargetDepth;
  final double tunnelIntensity;
  final double tunnelBeamWidth;
  final double tunnelBeamSoftness;
  final double tunnelAmbient;
  final Function(double) onTunnelTargetDepthChanged;
  final Function(double) onTunnelIntensityChanged;
  final Function(double) onTunnelBeamWidthChanged;
  final Function(double) onTunnelBeamSoftnessChanged;
  final Function(double) onTunnelAmbientChanged;
  
  // Cone Spotlight parameters (3D cone-based)
  final double? spotlightTargetX;
  final double spotlightLightX;
  final double spotlightLightY;
  final double spotlightLightZ;
  final double spotlightConeAngle;
  final double spotlightIntensity;
  final double spotlightBackgroundIntensity;
  final double spotlightFalloff;
  final String? spotlightTapMode;
  final Function(double) onSpotlightConeAngleChanged;
  final Function(double) onSpotlightLightXChanged;
  final Function(double) onSpotlightLightYChanged;
  final Function(double) onSpotlightLightZChanged;
  final Function(double) onSpotlightIntensityChanged;
  final Function(double) onSpotlightBackgroundIntensityChanged;
  final Function(double) onSpotlightFalloffChanged;
  final Function(String?) onSpotlightTapModeChanged;
  
  // Area Spotlighting parameters (2D Gaussian-based)
  final double? areaSpotlightXPosition;
  final double areaSpotlightSpread;
  final double areaSpotlightDepthTolerance;
  final double areaSpotlightEdgeBlur;
  final double areaSpotlightIntensity;
  final double areaSpotlightBackgroundIntensity;
  final double areaSpotlightFalloff;
  final Function(double) onAreaSpotlightSpreadChanged;
  final Function(double) onAreaSpotlightDepthToleranceChanged;
  final Function(double) onAreaSpotlightEdgeBlurChanged;
  final Function(double) onAreaSpotlightIntensityChanged;
  final Function(double) onAreaSpotlightBackgroundIntensityChanged;
  final Function(double) onAreaSpotlightFalloffChanged;
  
  // Zone lighting parameters
  final String? zoneLightingMode;
  final double zoneCenter;
  final double zoneBandwidth;
  final double zoneAngle;
  final String? selectedZoneRegion;
  final Map<String, Map<String, double>> zoneAdjustments;
  final Function(double) onZoneBandwidthChanged;
  final Function(double) onZoneAngleChanged;
  final VoidCallback onZoneConfigConfirmed;
  final Function(String) onZoneRegionSelected;
  final Function(String, double) onZoneAdjustmentChanged;
  final VoidCallback onZoneBackToRegions;

  const LightingSliders({
    super.key,
    this.selectedLightingOption,
    required this.currentMode,
    required this.tunnelTargetDepth,
    required this.tunnelIntensity,
    required this.tunnelBeamWidth,
    required this.tunnelBeamSoftness,
    required this.tunnelAmbient,
    required this.onTunnelTargetDepthChanged,
    required this.onTunnelIntensityChanged,
    required this.onTunnelBeamWidthChanged,
    required this.onTunnelBeamSoftnessChanged,
    required this.onTunnelAmbientChanged,
    // Cone Spotlight parameters
    this.spotlightTargetX,
    this.spotlightLightX = 0.0,
    this.spotlightLightY = 0.0,
    this.spotlightLightZ = 0.0,
    this.spotlightConeAngle = 30.0,
    this.spotlightIntensity = 1.5,
    this.spotlightBackgroundIntensity = 0.5,
    this.spotlightFalloff = 1.0,
    this.spotlightTapMode,
    required this.onSpotlightConeAngleChanged,
    required this.onSpotlightLightXChanged,
    required this.onSpotlightLightYChanged,
    required this.onSpotlightLightZChanged,
    required this.onSpotlightIntensityChanged,
    required this.onSpotlightBackgroundIntensityChanged,
    required this.onSpotlightFalloffChanged,
    required this.onSpotlightTapModeChanged,
    // Area Spotlighting parameters
    this.areaSpotlightXPosition,
    this.areaSpotlightSpread = 0.4,
    this.areaSpotlightDepthTolerance = 0.25,
    this.areaSpotlightEdgeBlur = 0.8,
    this.areaSpotlightIntensity = 2.0,
    this.areaSpotlightBackgroundIntensity = 0.3,
    this.areaSpotlightFalloff = 1.5,
    required this.onAreaSpotlightSpreadChanged,
    required this.onAreaSpotlightDepthToleranceChanged,
    required this.onAreaSpotlightEdgeBlurChanged,
    required this.onAreaSpotlightIntensityChanged,
    required this.onAreaSpotlightBackgroundIntensityChanged,
    required this.onAreaSpotlightFalloffChanged,
    this.zoneLightingMode,
    required this.zoneCenter,
    required this.zoneBandwidth,
    this.zoneAngle = 0.0,
    this.selectedZoneRegion,
    required this.zoneAdjustments,
    required this.onZoneBandwidthChanged,
    required this.onZoneAngleChanged,
    required this.onZoneConfigConfirmed,
    required this.onZoneRegionSelected,
    required this.onZoneAdjustmentChanged,
    required this.onZoneBackToRegions,
  });

  @override
  State<LightingSliders> createState() => _LightingSlidersState();
}

class _LightingSlidersState extends State<LightingSliders> {
  String? _selectedParameterId;

  @override
  void didUpdateWidget(LightingSliders oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset selected parameter when feature changes
    if (oldWidget.selectedLightingOption != widget.selectedLightingOption) {
      _selectedParameterId = null;
    }
    // Reset selected parameter when zone region changes
    if (widget.selectedLightingOption == 'Zone Lighting' &&
        widget.zoneLightingMode == 'adjusting' &&
        oldWidget.selectedZoneRegion != widget.selectedZoneRegion) {
      _selectedParameterId = null;
    }
  }

  /// Get parameter configurations for the currently selected feature
  List<ParameterConfig> _getParameterConfigs() {
    if (widget.currentMode != SpatialMode.lighting) {
      return [];
    }

    switch (widget.selectedLightingOption) {
      case 'Tunnel Lighting':
        return [
          ParameterConfig(
            id: 'tunnelDepth',
            label: 'Depth',
            min: 0.0,
            max: 1.0,
            getValue: () => widget.tunnelTargetDepth,
            onChanged: widget.onTunnelTargetDepthChanged,
          ),
          ParameterConfig(
            id: 'tunnelIntensity',
            label: 'Intensity',
            min: 0.0,
            max: 2.0,
            getValue: () => widget.tunnelIntensity,
            onChanged: widget.onTunnelIntensityChanged,
            valueFormatter: (v) => '${(v * 50).toStringAsFixed(0)}%',
          ),
          ParameterConfig(
            id: 'tunnelWidth',
            label: 'Width',
            min: 0.05,
            max: 0.5,
            getValue: () => widget.tunnelBeamWidth,
            onChanged: widget.onTunnelBeamWidthChanged,
          ),
          ParameterConfig(
            id: 'tunnelSoftness',
            label: 'Softness',
            min: 1.0,
            max: 20.0,
            getValue: () => widget.tunnelBeamSoftness,
            onChanged: widget.onTunnelBeamSoftnessChanged,
          ),
          ParameterConfig(
            id: 'tunnelAmbient',
            label: 'Ambient',
            min: 0.0,
            max: 1.0,
            getValue: () => widget.tunnelAmbient,
            onChanged: widget.onTunnelAmbientChanged,
          ),
        ];

      case 'Cone Spotlight':
        return [
          ParameterConfig(
            id: 'coneAngle',
            label: 'Cone Angle',
            min: 10.0,
            max: 100.0,
            getValue: () => widget.spotlightConeAngle,
            onChanged: widget.onSpotlightConeAngleChanged,
            valueFormatter: (v) => '${v.round()}°',
          ),
          ParameterConfig(
            id: 'lightX',
            label: 'Light X',
            min: -100.0,
            max: 200.0,
            getValue: () => widget.spotlightLightX,
            onChanged: widget.onSpotlightLightXChanged,
            valueFormatter: (v) => v.toStringAsFixed(1),
          ),
          ParameterConfig(
            id: 'lightY',
            label: 'Light Y',
            min: -100.0,
            max: 200.0,
            getValue: () => widget.spotlightLightY,
            onChanged: widget.onSpotlightLightYChanged,
            valueFormatter: (v) => v.toStringAsFixed(1),
          ),
          ParameterConfig(
            id: 'lightZ',
            label: 'Light Z',
            min: -100.0,
            max: 200.0,
            getValue: () => widget.spotlightLightZ,
            onChanged: widget.onSpotlightLightZChanged,
            valueFormatter: (v) => v.toStringAsFixed(1),
          ),
          ParameterConfig(
            id: 'spotlightIntensity',
            label: 'Intensity',
            min: 0.0,
            max: 10.0,
            getValue: () => widget.spotlightIntensity,
            onChanged: widget.onSpotlightIntensityChanged,
            valueFormatter: (v) => '${(v * 10).toStringAsFixed(1)}x',
          ),
          ParameterConfig(
            id: 'spotlightBackground',
            label: 'Background',
            min: 0.0,
            max: 1.0,
            getValue: () => widget.spotlightBackgroundIntensity,
            onChanged: widget.onSpotlightBackgroundIntensityChanged,
          ),
          ParameterConfig(
            id: 'spotlightFalloff',
            label: 'Falloff',
            min: 0.1,
            max: 5.0,
            getValue: () => widget.spotlightFalloff,
            onChanged: widget.onSpotlightFalloffChanged,
          ),
        ];

      case 'Area Spotlighting':
        return [
          ParameterConfig(
            id: 'areaSpread',
            label: 'Spread',
            min: 0.1,
            max: 1.0,
            getValue: () => widget.areaSpotlightSpread,
            onChanged: widget.onAreaSpotlightSpreadChanged,
          ),
          ParameterConfig(
            id: 'areaDepth',
            label: 'Depth',
            min: 0.05,
            max: 0.6,
            getValue: () => widget.areaSpotlightDepthTolerance,
            onChanged: widget.onAreaSpotlightDepthToleranceChanged,
          ),
          ParameterConfig(
            id: 'areaBlur',
            label: 'Blur',
            min: 0.1,
            max: 1.5,
            getValue: () => widget.areaSpotlightEdgeBlur,
            onChanged: widget.onAreaSpotlightEdgeBlurChanged,
          ),
          ParameterConfig(
            id: 'areaIntensity',
            label: 'Intensity',
            min: 0.5,
            max: 5.0,
            getValue: () => widget.areaSpotlightIntensity,
            onChanged: widget.onAreaSpotlightIntensityChanged,
            valueFormatter: (v) => '${(v * 20).toStringAsFixed(0)}%',
          ),
          ParameterConfig(
            id: 'areaBackground',
            label: 'Background',
            min: 0.0,
            max: 1.0,
            getValue: () => widget.areaSpotlightBackgroundIntensity,
            onChanged: widget.onAreaSpotlightBackgroundIntensityChanged,
          ),
          ParameterConfig(
            id: 'areaFalloff',
            label: 'Falloff',
            min: 0.3,
            max: 3.0,
            getValue: () => widget.areaSpotlightFalloff,
            onChanged: widget.onAreaSpotlightFalloffChanged,
          ),
        ];

      case 'Zone Lighting':
        // Zone configuration parameters (when in config mode)
        if (widget.zoneLightingMode == 'config') {
          return [
            ParameterConfig(
              id: 'zoneWidth',
              label: 'Width',
              min: 0.05,
              max: 0.8,
              getValue: () => widget.zoneBandwidth,
              onChanged: widget.onZoneBandwidthChanged,
              valueFormatter: (v) => '${(v * 100).toStringAsFixed(0)}%',
            ),
            ParameterConfig(
              id: 'zoneAngle',
              label: 'Angle',
              min: 0.0,
              max: 360.0,
              getValue: () => widget.zoneAngle,
              onChanged: widget.onZoneAngleChanged,
              valueFormatter: (v) => '${v.round()}°',
            ),
          ];
        }
        // Zone adjustments parameters (only when in adjusting mode)
        if (widget.zoneLightingMode == 'adjusting' && widget.selectedZoneRegion != null) {
          return [
            ParameterConfig(
              id: 'zoneBrightness',
              label: 'Brightness',
              min: -1.0,
              max: 1.0,
              getValue: () => widget.zoneAdjustments[widget.selectedZoneRegion!]!['brightness']!,
              onChanged: (value) => widget.onZoneAdjustmentChanged('brightness', value),
              valueFormatter: (v) => v >= 0
                  ? '+${(v * 100).toStringAsFixed(0)}%'
                  : '${(v * 100).toStringAsFixed(0)}%',
            ),
            ParameterConfig(
              id: 'zoneContrast',
              label: 'Contrast',
              min: -1.0,
              max: 1.0,
              getValue: () => widget.zoneAdjustments[widget.selectedZoneRegion!]!['contrast']!,
              onChanged: (value) => widget.onZoneAdjustmentChanged('contrast', value),
              valueFormatter: (v) => v >= 0
                  ? '+${(v * 100).toStringAsFixed(0)}%'
                  : '${(v * 100).toStringAsFixed(0)}%',
            ),
            ParameterConfig(
              id: 'zoneTint',
              label: 'Tint',
              min: -1.0,
              max: 1.0,
              getValue: () => widget.zoneAdjustments[widget.selectedZoneRegion!]!['tint']!,
              onChanged: (value) => widget.onZoneAdjustmentChanged('tint', value),
              valueFormatter: (v) => v >= 0
                  ? '+${(v * 100).toStringAsFixed(0)}%'
                  : '${(v * 100).toStringAsFixed(0)}%',
            ),
            ParameterConfig(
              id: 'zoneWarmth',
              label: 'Warmth',
              min: -1.0,
              max: 1.0,
              getValue: () => widget.zoneAdjustments[widget.selectedZoneRegion!]!['warmth']!,
              onChanged: (value) => widget.onZoneAdjustmentChanged('warmth', value),
              valueFormatter: (v) => v >= 0
                  ? '+${(v * 100).toStringAsFixed(0)}%'
                  : '${(v * 100).toStringAsFixed(0)}%',
            ),
          ];
        }
        return [];

      default:
        return [];
    }
  }

  /// Get the current parameter config for the selected parameter
  ParameterConfig? _getCurrentParameterConfig() {
    final configs = _getParameterConfigs();
    if (configs.isEmpty || _selectedParameterId == null) {
      return null;
    }
    return configs.firstWhere(
      (config) => config.id == _selectedParameterId,
      orElse: () => configs.first, // Default to first if not found
    );
  }

  /// Get the current value for the selected parameter
  double? _getCurrentParameterValue() {
    final config = _getCurrentParameterConfig();
    return config?.getValue();
  }

  /// Handle parameter value change
  void _onParameterValueChanged(double value) {
    final config = _getCurrentParameterConfig();
    config?.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final parameterConfigs = _getParameterConfigs();
    final currentConfig = _getCurrentParameterConfig();
    final currentValue = _getCurrentParameterValue();

    // Auto-select first parameter if none selected and parameters available
    if (_selectedParameterId == null && parameterConfigs.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _selectedParameterId = parameterConfigs.first.id;
          });
        }
      });
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Column(
        children: [
          // Zone Lighting UI - Step 1: Zone Configuration (use parameter slider pattern)
          if (widget.currentMode == SpatialMode.lighting &&
              widget.selectedLightingOption == 'Zone Lighting' &&
              widget.zoneLightingMode == 'config' &&
              parameterConfigs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Text(
                      'Tap on image to set zone center',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                            fontSize: 12,
                            decoration: TextDecoration.none,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  // Single slider for selected parameter (includes parameter buttons)
                  if (currentConfig != null && currentValue != null)
                    _buildSingleSlider(context, colors, currentConfig, currentValue, parameterConfigs),
                  const SizedBox(height: 12),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onZoneConfigConfirmed,
                      borderRadius: BorderRadius.circular(20),
                      // Enhanced ripple effect
                      splashColor: Colors.white.withValues(alpha: 0.3),
                      highlightColor: Colors.white.withValues(alpha: 0.1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Confirm Zone',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Zone Lighting UI - Step 2: Region Selection (keep existing UI)
          if (widget.currentMode == SpatialMode.lighting &&
              widget.selectedLightingOption == 'Zone Lighting' &&
              widget.zoneLightingMode == 'region_selection')
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Text(
                      'Select region to adjust',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                            fontSize: 10,
                            decoration: TextDecoration.none,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildZoneRegionButton(context, colors, 'Center', 'center'),
                      const SizedBox(width: 12),
                      _buildZoneRegionButton(context, colors, 'Far', 'far'),
                      const SizedBox(width: 12),
                      _buildZoneRegionButton(context, colors, 'Near', 'near'),
                    ],
                  ),
                ],
              ),
            ),

          // Zone Lighting UI - Step 3: Adjustments (use single slider pattern)
          if (widget.currentMode == SpatialMode.lighting &&
              widget.selectedLightingOption == 'Zone Lighting' &&
              widget.zoneLightingMode == 'adjusting' &&
              widget.selectedZoneRegion != null &&
              parameterConfigs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Text(
                      'Adjusting: ${widget.selectedZoneRegion!.toUpperCase()}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                            fontSize: 12,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  // Single slider (includes parameter buttons)
                  if (currentConfig != null && currentValue != null)
                    _buildSingleSlider(context, colors, currentConfig, currentValue, parameterConfigs),
                  const SizedBox(height: 12),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: widget.onZoneBackToRegions,
                      borderRadius: BorderRadius.circular(20),
                      // Enhanced ripple effect
                      splashColor: colors.accent.withValues(alpha: 0.2),
                      highlightColor: colors.accent.withValues(alpha: 0.1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        child: Text(
                          'Back to Regions',
                          style: TextStyle(
                            color: colors.accent,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Single slider pattern for Tunnel, Cone Spotlight, and Area Spotlighting
          if (widget.currentMode == SpatialMode.lighting &&
              widget.selectedLightingOption != null &&
              widget.selectedLightingOption != 'Zone Lighting' &&
              parameterConfigs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Column(
                children: [
                  // Instruction text
                  if (widget.selectedLightingOption == 'Cone Spotlight')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        widget.spotlightTargetX == null
                            ? 'Tap on image to position target'
                            : 'Cone Spotlight positioned. Select parameter to adjust.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.muted,
                              fontSize: 12,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (widget.selectedLightingOption == 'Area Spotlighting')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        widget.areaSpotlightXPosition == null
                            ? 'Tap on image to position spotlight'
                            : 'Area Spotlighting positioned. Select parameter to adjust.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.muted,
                              fontSize: 12,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  // Single slider (includes parameter buttons)
                  if (currentConfig != null && currentValue != null)
                    _buildSingleSlider(context, colors, currentConfig, currentValue, parameterConfigs),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Build single dynamic slider with tape slider and parameter bubbles
  Widget _buildSingleSlider(
    BuildContext context,
    AppColors colors,
    ParameterConfig config,
    double value,
    List<ParameterConfig> parameterConfigs,
  ) {
    return BarIntensitySlider(
      value: value.clamp(config.min, config.max),
      min: config.min,
      max: config.max,
      onChanged: _onParameterValueChanged,
      label: config.label,
      valueFormatter: config.valueFormatter,
      accentColor: colors.accent,
      barCount: 50,
      parameters: parameterConfigs,
      selectedParameterId: _selectedParameterId,
      onParameterSelected: (parameterId) {
        setState(() {
          _selectedParameterId = parameterId;
        });
      },
    );
  }

  Widget _buildZoneRegionButton(
    BuildContext context,
    AppColors colors,
    String label,
    String region,
  ) {
    final isSelected = widget.selectedZoneRegion == region;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => widget.onZoneRegionSelected(region),
        borderRadius: BorderRadius.circular(20),
        // Enhanced ripple effect
        splashColor: colors.accent.withValues(alpha: 0.3),
        highlightColor: colors.accent.withValues(alpha: 0.1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isSelected ? Colors.white : colors.text,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  decoration: TextDecoration.none,
                ) ?? const TextStyle(decoration: TextDecoration.none),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}
