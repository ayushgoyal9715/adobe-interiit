// Spatial Edit Screen
// - Top header with undo/redo buttons, "Spatial Edit" title with subtitle, and checkmark button
// - Large white canvas/preview area
// - Slider for adjustment
// - Edit options row (Lighting/Focus modes)
// - Bottom pill navigation (lower row) with Spatial Edit (highlighted), Magic Transfer, Drag and Drop, and Search button

import 'dart:async';
import 'dart:isolate';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/headers/editor_header.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/widgets/editor_gradient_background.dart';
import '../../../core/models/image_state.dart';
import '../../agent/widgets/agent_plan_stepper.dart';
import '../../spatial/widgets/spatial_mode_nav.dart';
import '../../spatial/widgets/spatial_navigation.dart';
import '../../spatial/widgets/lighting_sliders.dart';
import '../../spatial/widgets/spatial_edit_options_row.dart';
import '../../../core/utils/depth_mask_applier.dart';
import '../../../core/utils/depth_estimator.dart';
import '../../../core/utils/image_utils.dart';
import '../../../core/utils/mask_utils.dart';
import '../../../core/utils/coordinate_utils.dart';
import '../../../core/utils/base64_utils.dart';
import '../../../core/widgets/image_display.dart';
import '../../../core/widgets/loading_overlay.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../../../core/widgets/ripple_effect.dart';
import '../../../core/services/sam_service.dart';
import '../../../core/services/depth_service.dart';
import '../../../core/utils/progress_tracker.dart';
import '../../../core/isolates/isolate_communication.dart';
import '../../../core/services/exif_save_service.dart';
import '../../../core/models/edit_state.dart';
import '../../../core/models/feature_state_cache.dart';
import '../../spatial/widgets/feature_action_bar.dart';
import '../../../core/widgets/edit_feature_row.dart';
import 'dart:typed_data';
import 'dart:io';
import 'package:image/image.dart' as img;
import 'remove_screen.dart';
import 'move_screen.dart';

class SpatialScreen extends StatefulWidget {
  final NavTab selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onBack;
  final ImageState imageState;
  final bool isAgentMode;
  final Map<String, dynamic>? agentStepParams;
  final String? agentToolId;
  final VoidCallback? onAgentNext;
  final VoidCallback? onAgentSkip;
  final VoidCallback? onAgentPrevious;
  final VoidCallback? onExitAgentMode;
  final VoidCallback? onExitAgentModeWithReset;

  const SpatialScreen({
    super.key,
    required this.selectedTab,
    required this.imageState,
    this.onTabTap,
    this.onSearchTap,
    this.onBack,
    this.isAgentMode = false,
    this.agentStepParams,
    this.agentToolId,
    this.onAgentNext,
    this.onAgentSkip,
    this.onAgentPrevious,
    this.onExitAgentMode,
    this.onExitAgentModeWithReset,
  });

  @override
  State<SpatialScreen> createState() => _SpatialScreenState();
}

class _SpatialScreenState extends State<SpatialScreen> {
  SpatialMode _currentMode = SpatialMode.lighting;
  bool _isPillNavExpanded = false; // Track if pill nav is shown
  String?
  _selectedLightingOption; // Track selected lighting option for conditional sliders

  // Keys for mode-specific content widgets
  final GlobalKey _lightingKey = GlobalKey();
  final GlobalKey _focusKey = GlobalKey();
  final GlobalKey _imageKey =
      GlobalKey(); // Key for the image widget to get RenderBox
  bool _isProcessing = false;
  bool _isApplyingLightingMask = false; // Lock to prevent concurrent execution

  // Cache depth map for tap-to-select center position
  Float32List? _cachedDepthMap;
  int? _cachedImageWidth;
  int? _cachedImageHeight;

  // Ripple effect state
  Offset? _ripplePosition;
  bool _showRipple = false;

  // Debounce timers for slider updates

  // Tunnel lighting state variables
  double _tunnelTargetDepth = 0.5; // 0.0-1.0, maps to 0-100%
  double _tunnelIntensity = 1.0; // 0.0-2.0, maps to 0-200%
  double _tunnelBeamWidth = 0.2; // 0.05-0.5, maps to 5-50%
  double _tunnelBeamSoftness = 5.0; // 1.0-20.0
  double _tunnelAmbient = 0.2; // 0.0-1.0, maps to 0-100%
  Timer? _tunnelLightingDebounceTimer;

  // Cone Spotlight state variables (3D cone-based)
  double? _spotlightTargetX; // 0.0-1.0, target position X
  double? _spotlightTargetY; // 0.0-1.0, target position Y
  double? _spotlightTargetZ; // 0.0-1.0, target position Z (depth)
  double _spotlightLightX = 0.0; // -100 to 200, light source X
  double _spotlightLightY = 0.0; // -100 to 200, light source Y
  double _spotlightLightZ = 0.0; // -100 to 200, light source Z (depth)
  double _spotlightConeAngle = 30.0; // 10-100 degrees
  double _spotlightIntensity = 1.5; // 0.0-10.0
  double _spotlightBackgroundIntensity = 0.5; // 0.0-1.0
  double _spotlightFalloff = 1.0; // 0.1-5.0
  String? _spotlightTapMode; // 'target' or 'light'
  Timer? _spotlightDebounceTimer;

  // Area Spotlighting state variables (2D Gaussian-based)
  double? _areaSpotlightXPosition; // 0.0-1.0, from tap (null until tapped)
  double? _areaSpotlightYPosition; // 0.0-1.0, from tap (null until tapped)
  double? _areaSpotlightDepthPosition; // 0.0-1.0, from tap depth (null until tapped)
  double _areaSpotlightSpread = 0.4; // 0.1-1.0, maps to 10-100%
  double _areaSpotlightDepthTolerance = 0.25; // 0.05-0.6, maps to 5-60%
  double _areaSpotlightEdgeBlur = 0.8; // 0.1-1.5, maps to 10-150 pixels
  double _areaSpotlightIntensity = 2.0; // 0.5-5.0, maps to 50-500%
  double _areaSpotlightBackgroundIntensity = 0.3; // 0.0-1.0, maps to 0-100%
  double _areaSpotlightFalloff = 1.5; // 0.3-3.0
  Timer? _areaSpotlightDebounceTimer;

  // Zone lighting state variables
  String? _zoneLightingMode; // 'config', 'region_selection', 'adjusting'
  double _zoneCenter = 0.5; // 0.0-1.0, maps to 0-100%
  double _zoneBandwidth = 0.3; // 0.05-0.8, maps to 5-80%
  String? _selectedZoneRegion; // 'center', 'far', 'near'
  double? _zoneTapX; // Normalized X coordinate (0.0-1.0) of tap point
  double? _zoneTapY; // Normalized Y coordinate (0.0-1.0) of tap point
  double _zoneAngle = 0.0; // Rotation angle in degrees (0-360, default 0)
  Map<String, Map<String, double>> _zoneAdjustments = {
    'center': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
    'far': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
    'near': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
  };
  Timer? _zoneLightingDebounceTimer;

  // Original image reference for long-press preview
  File? _originalImage;
  bool _isShowingOriginal = false; // Track if long press is active

  // Feature state management for save/cancel workflow
  final FeatureStateCache _featureStateCache = FeatureStateCache();
  File? _savedProcessedImage; // Last saved processed image
  bool _isFeatureActive = false; // Whether a feature is currently active
  String? _activeFeatureName; // Name of currently active feature
  bool _hasUnsavedChanges = false; // Track if current state differs from saved
  bool _isLightingSubLevel = false; // Track when Lighting sub-options should be shown
  EditFeature? _selectedFeature; // Track selected feature button (Lighting, Move, Remove)

  // Sub-screen navigation
  Widget? _activeSubScreen; // RemoveScreen or MoveScreen when active

  // Services
  final SamService _samService = SamService();
  final DepthService _depthService = DepthService();

  // Progress tracking
  ProgressTracker? _progressTracker;

  void _applyAgentDefaults({bool shouldRebuild = false}) {
    if (!widget.isAgentMode) return;

    void updateState() {
      final params = widget.agentStepParams ?? const <String, dynamic>{};
      switch (widget.agentToolId) {
        case 'remove':
          // Automatically navigate to RemoveScreen in agent mode
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _activeSubScreen == null) {
              _onFeatureButtonTap(EditFeature.remove);
            }
          });
          break;
        case 'move':
          // Automatically navigate to MoveScreen in agent mode
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _activeSubScreen == null) {
              _onFeatureButtonTap(EditFeature.move);
            }
          });
          break;
        case 'relight':
          _currentMode = SpatialMode.lighting;
          
          // Handle lighting mode from params
          final mode = params['mode'] as String?;
          if (mode != null) {
            // Map mode to lighting option
            switch (mode) {
              case 'tunnel_lighting':
                _selectedLightingOption = 'Tunnel Lighting';
                // Set state flags for direct subfeature selection
                _isFeatureActive = true;
                _isLightingSubLevel = true;
                _activeFeatureName = 'Tunnel Lighting';
                _isPillNavExpanded = false;
                _selectedFeature = EditFeature.lighting;
                // Extract tunnel parameters
                final tunnel = params['tunnel'] as Map<String, dynamic>?;
                if (tunnel != null) {
                  _tunnelTargetDepth = (tunnel['depth'] as num?)?.toDouble() ?? _tunnelTargetDepth;
                  _tunnelIntensity = (tunnel['intensity'] as num?)?.toDouble() ?? _tunnelIntensity;
                  _tunnelBeamWidth = (tunnel['width'] as num?)?.toDouble() ?? _tunnelBeamWidth;
                  _tunnelBeamSoftness = (tunnel['softness'] as num?)?.toDouble() ?? _tunnelBeamSoftness;
                  _tunnelAmbient = (tunnel['ambient'] as num?)?.toDouble() ?? _tunnelAmbient;
                }
                break;
              case 'cone_spotlight':
                _selectedLightingOption = 'Cone Spotlight';
                // Set state flags for direct subfeature selection
                _isFeatureActive = true;
                _isLightingSubLevel = true;
                _activeFeatureName = 'Cone Spotlight';
                _isPillNavExpanded = false;
                _selectedFeature = EditFeature.lighting;
                // Extract cone parameters
                final cone = params['cone'] as Map<String, dynamic>?;
                if (cone != null) {
                  _spotlightConeAngle = (cone['coneAngle'] as num?)?.toDouble() ?? _spotlightConeAngle;
                  _spotlightLightX = (cone['lightX'] as num?)?.toDouble() ?? _spotlightLightX;
                  _spotlightLightY = (cone['lightY'] as num?)?.toDouble() ?? _spotlightLightY;
                  _spotlightLightZ = (cone['lightZ'] as num?)?.toDouble() ?? _spotlightLightZ;
                  _spotlightIntensity = (cone['intensity'] as num?)?.toDouble() ?? _spotlightIntensity;
                  _spotlightBackgroundIntensity = (cone['background'] as num?)?.toDouble() ?? _spotlightBackgroundIntensity;
                  _spotlightFalloff = (cone['falloff'] as num?)?.toDouble() ?? _spotlightFalloff;
                }
                break;
              case 'area_spotlighting':
                _selectedLightingOption = 'Area Spotlighting';
                // Set state flags for direct subfeature selection
                _isFeatureActive = true;
                _isLightingSubLevel = true;
                _activeFeatureName = 'Area Spotlighting';
                _isPillNavExpanded = false;
                _selectedFeature = EditFeature.lighting;
                // Extract area parameters
                final area = params['area'] as Map<String, dynamic>?;
                if (area != null) {
                  _areaSpotlightSpread = (area['spread'] as num?)?.toDouble() ?? _areaSpotlightSpread;
                  _areaSpotlightDepthTolerance = (area['depth'] as num?)?.toDouble() ?? _areaSpotlightDepthTolerance;
                  _areaSpotlightEdgeBlur = (area['blur'] as num?)?.toDouble() ?? _areaSpotlightEdgeBlur;
                  _areaSpotlightIntensity = (area['intensity'] as num?)?.toDouble() ?? _areaSpotlightIntensity;
                  _areaSpotlightBackgroundIntensity = (area['background'] as num?)?.toDouble() ?? _areaSpotlightBackgroundIntensity;
                  _areaSpotlightFalloff = (area['falloff'] as num?)?.toDouble() ?? _areaSpotlightFalloff;
                }
                break;
              case 'zone_lighting':
                _selectedLightingOption = 'Zone Lighting';
                // Set state flags for direct subfeature selection
                _isFeatureActive = true;
                _isLightingSubLevel = true;
                _activeFeatureName = 'Zone Lighting';
                _isPillNavExpanded = false;
                _selectedFeature = EditFeature.lighting;
                _zoneLightingMode = 'config'; // Set mode to show width and angle controls
                // Extract zone parameters
                final zone = params['zone'] as Map<String, dynamic>?;
                if (zone != null) {
                  _zoneBandwidth = (zone['width'] as num?)?.toDouble() ?? _zoneBandwidth;
                  _zoneAngle = (zone['angle'] as num?)?.toDouble() ?? _zoneAngle;
                }
                // Extract zone adjustments
                final adjustments = params['zoneAdjustments'] as Map<String, dynamic>?;
                if (adjustments != null) {
                  final zoneId = params['zoneId'] as String?;
                  if (zoneId != null && ['center', 'far', 'near'].contains(zoneId)) {
                    _selectedZoneRegion = zoneId;
                    final zoneAdjustments = _zoneAdjustments[zoneId];
                    if (zoneAdjustments != null) {
                      final currentBrightness = zoneAdjustments['brightness'] as double? ?? 0.0;
                      final currentContrast = zoneAdjustments['contrast'] as double? ?? 0.0;
                      final currentTint = zoneAdjustments['tint'] as double? ?? 0.0;
                      final currentWarmth = zoneAdjustments['warmth'] as double? ?? 0.0;
                      zoneAdjustments['brightness'] = (adjustments['brightness'] as num?)?.toDouble() ?? currentBrightness;
                      zoneAdjustments['contrast'] = (adjustments['contrast'] as num?)?.toDouble() ?? currentContrast;
                      zoneAdjustments['tint'] = (adjustments['tint'] as num?)?.toDouble() ?? currentTint;
                      zoneAdjustments['warmth'] = (adjustments['warmth'] as num?)?.toDouble() ?? currentWarmth;
                    }
                  }
                }
                break;
            }
          } else {
            // When relight is used without a specific mode, show all lighting subfeatures
            _isFeatureActive = true;
            _isLightingSubLevel = true;
            _activeFeatureName = 'Lighting';
            _isPillNavExpanded = false;
            _selectedFeature = EditFeature.lighting;
            _selectedLightingOption = null; // Show all options in SpatialEditOptionsRow
            // Do NOT set _zoneLightingMode or any subfeature-specific state
          }
          break;
        case 'tunnel_lighting':
          _currentMode = SpatialMode.lighting;
          _selectedLightingOption = 'Tunnel Lighting';
          // Set state flags for direct subfeature selection
          _isFeatureActive = true;
          _isLightingSubLevel = true;
          _activeFeatureName = 'Tunnel Lighting';
          _isPillNavExpanded = false;
          _selectedFeature = EditFeature.lighting;
          // Extract tunnel parameters
          final tunnel = params['tunnel'] as Map<String, dynamic>?;
          if (tunnel != null) {
            _tunnelTargetDepth = (tunnel['depth'] as num?)?.toDouble() ?? _tunnelTargetDepth;
            _tunnelIntensity = (tunnel['intensity'] as num?)?.toDouble() ?? _tunnelIntensity;
            _tunnelBeamWidth = (tunnel['width'] as num?)?.toDouble() ?? _tunnelBeamWidth;
            _tunnelBeamSoftness = (tunnel['softness'] as num?)?.toDouble() ?? _tunnelBeamSoftness;
            _tunnelAmbient = (tunnel['ambient'] as num?)?.toDouble() ?? _tunnelAmbient;
          }
          break;
        case 'zone_lighting':
          _currentMode = SpatialMode.lighting;
          _selectedLightingOption = 'Zone Lighting';
          // Set state flags for direct subfeature selection
          _isFeatureActive = true;
          _isLightingSubLevel = true;
          _activeFeatureName = 'Zone Lighting';
          _isPillNavExpanded = false;
          _selectedFeature = EditFeature.lighting;
          _zoneLightingMode = 'config'; // Set mode to show width and angle controls
          // Extract zone parameters
          final zone = params['zone'] as Map<String, dynamic>?;
          if (zone != null) {
            _zoneBandwidth = (zone['width'] as num?)?.toDouble() ?? _zoneBandwidth;
            _zoneAngle = (zone['angle'] as num?)?.toDouble() ?? _zoneAngle;
          }
          // Extract zone adjustments
          final adjustments = params['zoneAdjustments'] as Map<String, dynamic>?;
          if (adjustments != null) {
            final zoneId = params['zoneId'] as String?;
            if (zoneId != null && ['center', 'far', 'near'].contains(zoneId)) {
              _selectedZoneRegion = zoneId;
              final zoneAdjustments = _zoneAdjustments[zoneId];
              if (zoneAdjustments != null) {
                final currentBrightness = zoneAdjustments['brightness'] as double? ?? 0.0;
                final currentContrast = zoneAdjustments['contrast'] as double? ?? 0.0;
                final currentTint = zoneAdjustments['tint'] as double? ?? 0.0;
                final currentWarmth = zoneAdjustments['warmth'] as double? ?? 0.0;
                zoneAdjustments['brightness'] = (adjustments['brightness'] as num?)?.toDouble() ?? currentBrightness;
                zoneAdjustments['contrast'] = (adjustments['contrast'] as num?)?.toDouble() ?? currentContrast;
                zoneAdjustments['tint'] = (adjustments['tint'] as num?)?.toDouble() ?? currentTint;
                zoneAdjustments['warmth'] = (adjustments['warmth'] as num?)?.toDouble() ?? currentWarmth;
              }
            }
          }
          break;
        case 'cone_spotlight':
          _currentMode = SpatialMode.lighting;
          _selectedLightingOption = 'Cone Spotlight';
          // Set state flags for direct subfeature selection
          _isFeatureActive = true;
          _isLightingSubLevel = true;
          _activeFeatureName = 'Cone Spotlight';
          _isPillNavExpanded = false;
          _selectedFeature = EditFeature.lighting;
          // Extract cone parameters
          final cone = params['cone'] as Map<String, dynamic>?;
          if (cone != null) {
            _spotlightConeAngle = (cone['coneAngle'] as num?)?.toDouble() ?? _spotlightConeAngle;
            _spotlightLightX = (cone['lightX'] as num?)?.toDouble() ?? _spotlightLightX;
            _spotlightLightY = (cone['lightY'] as num?)?.toDouble() ?? _spotlightLightY;
            _spotlightLightZ = (cone['lightZ'] as num?)?.toDouble() ?? _spotlightLightZ;
            _spotlightIntensity = (cone['intensity'] as num?)?.toDouble() ?? _spotlightIntensity;
            _spotlightBackgroundIntensity = (cone['background'] as num?)?.toDouble() ?? _spotlightBackgroundIntensity;
            _spotlightFalloff = (cone['falloff'] as num?)?.toDouble() ?? _spotlightFalloff;
          }
          break;
        case 'area_spotlighting':
          _currentMode = SpatialMode.lighting;
          _selectedLightingOption = 'Area Spotlighting';
          // Set state flags for direct subfeature selection
          _isFeatureActive = true;
          _isLightingSubLevel = true;
          _activeFeatureName = 'Area Spotlighting';
          _isPillNavExpanded = false;
          _selectedFeature = EditFeature.lighting;
          // Extract area parameters
          final area = params['area'] as Map<String, dynamic>?;
          if (area != null) {
            _areaSpotlightSpread = (area['spread'] as num?)?.toDouble() ?? _areaSpotlightSpread;
            _areaSpotlightDepthTolerance = (area['depth'] as num?)?.toDouble() ?? _areaSpotlightDepthTolerance;
            _areaSpotlightEdgeBlur = (area['blur'] as num?)?.toDouble() ?? _areaSpotlightEdgeBlur;
            _areaSpotlightIntensity = (area['intensity'] as num?)?.toDouble() ?? _areaSpotlightIntensity;
            _areaSpotlightBackgroundIntensity = (area['background'] as num?)?.toDouble() ?? _areaSpotlightBackgroundIntensity;
            _areaSpotlightFalloff = (area['falloff'] as num?)?.toDouble() ?? _areaSpotlightFalloff;
          }
          break;
        default:
          break;
      }
    }

    if (shouldRebuild && mounted) {
      setState(updateState);
    } else {
      updateState();
    }
  }

  String _getSubtitle() {
    if (_currentMode == SpatialMode.lighting) return 'Lighting';
    if (_currentMode == SpatialMode.remove) return 'Remove';
    if (_currentMode == SpatialMode.move) return 'Move';
    return '';
  }

  void _updateProcessingState(bool isProcessing) {
    if (mounted) {
      setState(() {
        _isProcessing = isProcessing;
      });
    }
  }

  void _onTunnelTargetDepthChanged(double value) {
    setState(() {
      _tunnelTargetDepth = value;
      _hasUnsavedChanges = _checkForUnsavedChanges();
    });
    _tunnelLightingDebounceTimer?.cancel();
    _tunnelLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && _selectedLightingOption == 'Tunnel Lighting') {
        _applyLightingMask();
      }
    });
  }

  void _onTunnelIntensityChanged(double value) {
    setState(() {
      _tunnelIntensity = value;
      _hasUnsavedChanges = _checkForUnsavedChanges();
    });
    _tunnelLightingDebounceTimer?.cancel();
    _tunnelLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && _selectedLightingOption == 'Tunnel Lighting') {
        _applyLightingMask();
      }
    });
  }

  void _onTunnelBeamWidthChanged(double value) {
    setState(() {
      _tunnelBeamWidth = value;
    });
    _tunnelLightingDebounceTimer?.cancel();
    _tunnelLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && _selectedLightingOption == 'Tunnel Lighting') {
        _applyLightingMask();
      }
    });
  }

  void _onTunnelBeamSoftnessChanged(double value) {
    setState(() {
      _tunnelBeamSoftness = value;
    });
    _tunnelLightingDebounceTimer?.cancel();
    _tunnelLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && _selectedLightingOption == 'Tunnel Lighting') {
        _applyLightingMask();
      }
    });
  }

  void _onTunnelAmbientChanged(double value) {
    setState(() {
      _tunnelAmbient = value;
    });
    _tunnelLightingDebounceTimer?.cancel();
    _tunnelLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted && _selectedLightingOption == 'Tunnel Lighting') {
        _applyLightingMask();
      }
    });
  }

  // Cone Spotlight handlers
  void _onSpotlightConeAngleChanged(double value) {
    setState(() {
      _spotlightConeAngle = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightLightXChanged(double value) {
    setState(() {
      _spotlightLightX = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightLightYChanged(double value) {
    setState(() {
      _spotlightLightY = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightLightZChanged(double value) {
    setState(() {
      _spotlightLightZ = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightIntensityChanged(double value) {
    setState(() {
      _spotlightIntensity = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightBackgroundIntensityChanged(double value) {
    setState(() {
      _spotlightBackgroundIntensity = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightFalloffChanged(double value) {
    setState(() {
      _spotlightFalloff = value;
    });
    _spotlightDebounceTimer?.cancel();
    _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Cone Spotlight' &&
          _spotlightTargetX != null) {
        _applyLightingMask();
      }
    });
  }

  void _onSpotlightTapModeChanged(String? mode) {
    setState(() {
      _spotlightTapMode = mode;
    });
  }

  // Area Spotlighting handlers
  void _onAreaSpotlightSpreadChanged(double value) {
    setState(() {
      _areaSpotlightSpread = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  void _onAreaSpotlightDepthToleranceChanged(double value) {
    setState(() {
      _areaSpotlightDepthTolerance = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  void _onAreaSpotlightEdgeBlurChanged(double value) {
    setState(() {
      _areaSpotlightEdgeBlur = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  void _onAreaSpotlightIntensityChanged(double value) {
    setState(() {
      _areaSpotlightIntensity = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  void _onAreaSpotlightBackgroundIntensityChanged(double value) {
    setState(() {
      _areaSpotlightBackgroundIntensity = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  void _onAreaSpotlightFalloffChanged(double value) {
    setState(() {
      _areaSpotlightFalloff = value;
    });
    _areaSpotlightDebounceTimer?.cancel();
    _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Area Spotlighting' &&
          _areaSpotlightXPosition != null) {
        _applyLightingMask();
      }
    });
  }

  Future<void> _applyLightingMask() async {
    // Prevent concurrent execution
    if (_isApplyingLightingMask) {
      print('[SpatialScreen] Skipping concurrent _applyLightingMask call');
      return;
    }

    if (widget.imageState.selectedImage == null ||
        _selectedLightingOption == null)
      return;

    // For zone lighting, apply visualization in config mode, actual adjustments in adjusting mode
    final bool isZoneConfigMode =
        _selectedLightingOption == 'Zone Lighting' &&
        _zoneLightingMode == 'config';
    final bool isZoneAdjustingMode =
        _selectedLightingOption == 'Zone Lighting' &&
        _zoneLightingMode == 'adjusting';

    if (_selectedLightingOption == 'Zone Lighting' &&
        !isZoneConfigMode &&
        !isZoneAdjustingMode) {
      return;
    }

    // Set lock
    setState(() {
      _isApplyingLightingMask = true;
      _isProcessing = true;
    });
    _updateProcessingState(true);

    try {
      // Always use the committed image (selectedImage) as the base
      // After clicking checkmark, processedImage becomes the new selectedImage (committed to cache)
      // The selectedImage is the committed/cached image that should be used for all features
      final baseImageFile = widget.imageState.selectedImage!;

      // Cache depth map for tap-to-select (always use the committed/selected image for depth estimation)
      // This ensures depth map matches the base image being used
      if (_cachedDepthMap == null) {
        _cachedDepthMap = await estimateDepth(
          baseImageFile.path,
          useCache: true,
        );
        // Get image dimensions from the base image
        final image = await decodeImageFile(baseImageFile);
        if (image != null) {
          _cachedImageWidth = image.width;
          _cachedImageHeight = image.height;
        }
      }

      final processedFile = await applyDepthMaskToImage(
        imageFile:
            baseImageFile, // Always use committed image (selectedImage) as base
        feature: _selectedLightingOption!,
        mode: SpatialMode.lighting,
        sliderValue:
            0.5, // Not used anymore, but kept for backward compatibility
        tunnelTargetDepth: _selectedLightingOption == 'Tunnel Lighting'
            ? _tunnelTargetDepth
            : null,
        tunnelIntensity: _selectedLightingOption == 'Tunnel Lighting'
            ? _tunnelIntensity
            : null,
        tunnelBeamWidth: _selectedLightingOption == 'Tunnel Lighting'
            ? _tunnelBeamWidth
            : null,
        tunnelBeamSoftness: _selectedLightingOption == 'Tunnel Lighting'
            ? _tunnelBeamSoftness
            : null,
        tunnelAmbient: _selectedLightingOption == 'Tunnel Lighting'
            ? _tunnelAmbient
            : null,
        // Cone Spotlight parameters (3D cone-based)
        spotlightTargetX: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightTargetX
            : null,
        spotlightTargetY: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightTargetY
            : null,
        spotlightTargetZ: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightTargetZ
            : null,
        spotlightLightX: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightLightX
            : null,
        spotlightLightY: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightLightY
            : null,
        spotlightLightZ: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightLightZ
            : null,
        spotlightConeAngle: _selectedLightingOption == 'Cone Spotlight'
            ? _spotlightConeAngle
            : null,
        spotlightIntensity: (_selectedLightingOption == 'Cone Spotlight' ||
                _selectedLightingOption == 'Area Spotlighting')
            ? (_selectedLightingOption == 'Cone Spotlight'
                ? _spotlightIntensity
                : _areaSpotlightIntensity)
            : null,
        spotlightBackgroundIntensity:
            (_selectedLightingOption == 'Cone Spotlight' ||
                    _selectedLightingOption == 'Area Spotlighting')
                ? (_selectedLightingOption == 'Cone Spotlight'
                    ? _spotlightBackgroundIntensity
                    : _areaSpotlightBackgroundIntensity)
                : null,
        spotlightFalloff: (_selectedLightingOption == 'Cone Spotlight' ||
                _selectedLightingOption == 'Area Spotlighting')
            ? (_selectedLightingOption == 'Cone Spotlight'
                ? _spotlightFalloff
                : _areaSpotlightFalloff)
            : null,
        // Area Spotlighting parameters (2D Gaussian-based)
        spotlightXPosition: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightXPosition
            : null,
        spotlightYPosition: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightYPosition
            : null,
        spotlightDepthPosition: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightDepthPosition
            : null,
        spotlightSpread: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightSpread
            : null,
        spotlightDepthTolerance: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightDepthTolerance
            : null,
        spotlightEdgeBlur: _selectedLightingOption == 'Area Spotlighting'
            ? _areaSpotlightEdgeBlur
            : null,
        // Zone lighting parameters
        zoneCenter: _selectedLightingOption == 'Zone Lighting'
            ? _zoneCenter
            : null,
        zoneBandwidth: _selectedLightingOption == 'Zone Lighting'
            ? _zoneBandwidth
            : null,
        zoneAngle:
            _selectedLightingOption == 'Zone Lighting' &&
                _zoneTapX != null &&
                _zoneTapY != null
            ? _zoneAngle.clamp(0.0, 180.0)
            : null,
        zoneTapX: _selectedLightingOption == 'Zone Lighting' ? _zoneTapX : null,
        zoneTapY: _selectedLightingOption == 'Zone Lighting' ? _zoneTapY : null,
        centerBrightness: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['center']!['brightness']!
            : null,
        centerContrast: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['center']!['contrast']!
            : null,
        centerTint: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['center']!['tint']!
            : null,
        centerWarmth: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['center']!['warmth']!
            : null,
        farBrightness: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['far']!['brightness']!
            : null,
        farContrast: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['far']!['contrast']!
            : null,
        farTint: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['far']!['tint']!
            : null,
        farWarmth: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['far']!['warmth']!
            : null,
        nearBrightness: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['near']!['brightness']!
            : null,
        nearContrast: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['near']!['contrast']!
            : null,
        nearTint: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['near']!['tint']!
            : null,
        nearWarmth: _selectedLightingOption == 'Zone Lighting'
            ? _zoneAdjustments['near']!['warmth']!
            : null,
        visualizeZone: isZoneConfigMode,
      );

      // Add debug print
      if (_selectedLightingOption == 'Zone Lighting') {
        print("🔍 DEBUG: Zone Lighting Parameters:");
        print("  Mode: $_zoneLightingMode");
        print("  Tap X: $_zoneTapX, Tap Y: $_zoneTapY");
        print("  Angle: $_zoneAngle");
        print("  Center: $_zoneCenter, Bandwidth: $_zoneBandwidth");
      }

      if (processedFile != null && mounted) {
        widget.imageState.setProcessedImage(processedFile);
        // Force rebuild to show new image and update unsaved changes
        setState(() {
          _hasUnsavedChanges = _checkForUnsavedChanges();
        });
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(context, 'Error applying lighting mask: $e');
        print('[SpatialScreen] Error in _applyLightingMask: $e');
      }
    } finally {
      // Always release lock
      if (mounted) {
        setState(() {
          _isApplyingLightingMask = false;
          _isProcessing = false;
        });
        _updateProcessingState(false);
      }
    }
  }

  void _onImageTap(TapDownDetails details) async {
    print("=== TAP DETECTED ===");
    print("Current mode: $_currentMode");
    print("Selected option: $_selectedLightingOption");

    // Show ripple effect at tap position
    setState(() {
      _ripplePosition = details.localPosition;
      _showRipple = true;
    });

    // Hide ripple after animation completes
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() {
          _showRipple = false;
        });
      }
    });

    // Handle tap for Cone Spotlight or Area Spotlighting
    final isSpotLighting =
        _currentMode == SpatialMode.lighting &&
        (_selectedLightingOption == 'Cone Spotlight' ||
            _selectedLightingOption == 'Area Spotlighting');

    // Handle tap for Zone Lighting (config mode)
    final isZoneLighting =
        _currentMode == SpatialMode.lighting &&
        _selectedLightingOption == 'Zone Lighting' &&
        _zoneLightingMode == 'config';

    if (isSpotLighting) {
      // Handle Spotlight tap (both Cone Spotlight and Area Spotlighting)
      await _handleSpotlightTap(details);
    } else if (isZoneLighting) {
      // Handle Zone Lighting tap
      await _handleZoneLightingTap(details);
    } else {
      print("❌ Tap ignored: No applicable feature selected");
      return;
    }
  }


  img.Image _resizeImageForProcessing(img.Image image) {
    const maxDimension = 2048;
    if (image.width <= maxDimension && image.height <= maxDimension) {
      return image;
    }

    final scale =
        maxDimension /
        (image.width > image.height ? image.width : image.height);
    final newWidth = (image.width * scale).round();
    final newHeight = (image.height * scale).round();

    return img.copyResize(
      image,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.linear,
    );
  }

  /// Build EditState from current state variables for EXIF saving
  EditState _buildEditState() {
    // Build Cone Spotlight state
    SpotlightState? spotlightState;
    if (_selectedLightingOption == 'Cone Spotlight') {
      spotlightState = SpotlightState(
        targetX: _spotlightTargetX,
        targetY: _spotlightTargetY,
        targetZ: _spotlightTargetZ,
        lightX: _spotlightLightX,
        lightY: _spotlightLightY,
        lightZ: _spotlightLightZ,
        coneAngle: _spotlightConeAngle,
        intensity: _spotlightIntensity,
        backgroundIntensity: _spotlightBackgroundIntensity,
        falloff: _spotlightFalloff,
        tapMode: _spotlightTapMode,
      );
    }

    // Build Area Spotlighting state
    AreaSpotlightState? areaSpotlightState;
    if (_selectedLightingOption == 'Area Spotlighting') {
      areaSpotlightState = AreaSpotlightState(
        xPosition: _areaSpotlightXPosition,
        yPosition: _areaSpotlightYPosition,
        depthPosition: _areaSpotlightDepthPosition,
        spread: _areaSpotlightSpread,
        depthTolerance: _areaSpotlightDepthTolerance,
        edgeBlur: _areaSpotlightEdgeBlur,
        intensity: _areaSpotlightIntensity,
        backgroundIntensity: _areaSpotlightBackgroundIntensity,
        falloff: _areaSpotlightFalloff,
      );
    }

    // Build Tunnel Lighting state
    TunnelLightingState? tunnelLightingState;
    if (_selectedLightingOption == 'Tunnel Lighting') {
      tunnelLightingState = TunnelLightingState(
        targetDepth: _tunnelTargetDepth,
        intensity: _tunnelIntensity,
        beamWidth: _tunnelBeamWidth,
        beamSoftness: _tunnelBeamSoftness,
        ambient: _tunnelAmbient,
      );
    }

    // Build Zone Lighting state
    ZoneLightingState? zoneLightingState;
    if (_selectedLightingOption == 'Zone Lighting') {
      zoneLightingState = ZoneLightingState(
        center: _zoneCenter,
        bandwidth: _zoneBandwidth,
        angle: _zoneTapX != null && _zoneTapY != null ? _zoneAngle : null,
        tapX: _zoneTapX,
        tapY: _zoneTapY,
        adjustments: _zoneAdjustments,
        mode: _zoneLightingMode,
        selectedRegion: _selectedZoneRegion,
      );
    }

    // Focus state is not currently tracked in this screen
    // If needed, add focus state variables and build here

    return EditState(
      spotlight: spotlightState,
      areaSpotlight: areaSpotlightState,
      tunnelLighting: tunnelLightingState,
      zoneLighting: zoneLightingState,
      focus: null, // Focus state not implemented in this screen yet
    );
  }


  Future<void> _handleZoneLightingTap(TapDownDetails details) async {
    print("=== ZONE LIGHTING TAP DETECTED ===");

    if (widget.imageState.selectedImage == null) {
      print("❌ Tap ignored: No image selected");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an image first')),
        );
      }
      return;
    }

    // Show loading indicator
    setState(() {
      _isProcessing = true;
    });

    try {
      // Load depth map if not cached
      if (_cachedDepthMap == null ||
          _cachedImageWidth == null ||
          _cachedImageHeight == null) {
        print("⚠️ Depth map not cached, loading...");
        _cachedDepthMap = await estimateDepth(
          widget.imageState.selectedImage!.path,
          useCache: true,
        );
        final image = await decodeImageFile(widget.imageState.selectedImage!);
        if (image != null) {
          _cachedImageWidth = image.width;
          _cachedImageHeight = image.height;
          print(
            "✅ Depth map loaded: ${_cachedImageWidth}x${_cachedImageHeight}",
          );
        } else {
          throw Exception('Failed to decode image');
        }
      }

      if (_cachedImageWidth == null ||
          _cachedImageHeight == null ||
          _cachedDepthMap == null) {
        throw Exception('Failed to load depth map or image dimensions');
      }

      // Get tap position
      final localPosition = details.localPosition;
      final RenderBox? renderBox =
          _imageKey.currentContext?.findRenderObject() as RenderBox?;
      double gestureWidth = 300.0;
      double gestureHeight = 300.0;

      if (renderBox != null) {
        gestureWidth = renderBox.size.width;
        gestureHeight = renderBox.size.height;
      }

      // Convert to normalized coordinates (0.0 to 1.0)
      final normalizedX = (localPosition.dx / gestureWidth).clamp(0.0, 1.0);
      final normalizedY = (localPosition.dy / gestureHeight).clamp(0.0, 1.0);

      // Convert to image pixel coordinates
      final imageX = (normalizedX * _cachedImageWidth!).round().clamp(
        0,
        _cachedImageWidth! - 1,
      );
      final imageY = (normalizedY * _cachedImageHeight!).round().clamp(
        0,
        _cachedImageHeight! - 1,
      );

      // Get depth value at tapped position
      final depthIndex = imageY * _cachedImageWidth! + imageX;

      if (depthIndex >= 0 && depthIndex < _cachedDepthMap!.length) {
        final depthValue = _cachedDepthMap![depthIndex];

        print(
          "Zone lighting tap at: X=$normalizedX, Y=$normalizedY, Depth=$depthValue",
        );

        // Update zone center based on tap location's depth and store tap coordinates
        setState(() {
          _zoneCenter = depthValue.clamp(0.0, 1.0);
          _zoneTapX = normalizedX;
          _zoneTapY = normalizedY;
          _zoneAngle = 0.0; // Reset angle when new tap point is set
          _isProcessing = false;
        });

        // Trigger immediate visualization update
        await _applyLightingMask();
      } else {
        throw Exception('Invalid depth index: $depthIndex (out of range)');
      }
    } catch (e) {
      print("❌ Error in zone lighting tap: $e");
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error setting zone center: $e')),
        );
      }
    }
  }

  Future<void> _handleSpotlightTap(TapDownDetails details) async {
    print("=== SPOTLIGHT TAP DETECTED ===");

    if (widget.imageState.selectedImage == null) {
      print("❌ Tap ignored: No image selected");
      return;
    }

    // Load depth map if not cached
    if (_cachedDepthMap == null) {
      print("⚠️ Depth map not cached, loading...");
      try {
        _cachedDepthMap = await estimateDepth(
          widget.imageState.selectedImage!.path,
          useCache: true,
        );
        final image = await decodeImageFile(widget.imageState.selectedImage!);
        if (image != null) {
          _cachedImageWidth = image.width;
          _cachedImageHeight = image.height;
          print(
            "✅ Depth map loaded: ${_cachedImageWidth}x${_cachedImageHeight}",
          );
        }
      } catch (e) {
        print("❌ Error loading depth map: $e");
        return;
      }
    }

    if (_cachedImageWidth == null || _cachedImageHeight == null) {
      print("❌ Image dimensions not available");
      return;
    }

    // Get tap position
    final localPosition = details.localPosition;
    final RenderBox? renderBox =
        _imageKey.currentContext?.findRenderObject() as RenderBox?;
    double gestureWidth = 300.0;
    double gestureHeight = 300.0;

    if (renderBox != null) {
      gestureWidth = renderBox.size.width;
      gestureHeight = renderBox.size.height;
    }

    // Convert to normalized coordinates (0.0 to 1.0)
    final normalizedX = (localPosition.dx / gestureWidth).clamp(0.0, 1.0);
    final normalizedY = (localPosition.dy / gestureHeight).clamp(0.0, 1.0);

    // Convert to image pixel coordinates
    final imageX = (normalizedX * _cachedImageWidth!).round().clamp(
      0,
      _cachedImageWidth! - 1,
    );
    final imageY = (normalizedY * _cachedImageHeight!).round().clamp(
      0,
      _cachedImageHeight! - 1,
    );

    // Get depth value at tapped position
    final depthIndex = imageY * _cachedImageWidth! + imageX;

    if (depthIndex >= 0 && depthIndex < _cachedDepthMap!.length) {
      final depthValue = _cachedDepthMap![depthIndex];

      print(
        "Spotlight tap at: X=$normalizedX, Y=$normalizedY, Depth=$depthValue",
      );

      // Update spotlight position based on selected type
      setState(() {
        if (_selectedLightingOption == 'Cone Spotlight') {
          // Cone Spotlight: Set target or light position based on tap mode
          if (_spotlightTapMode == 'light') {
            // Convert normalized coordinates (0.0-1.0) to -100 to 200 range
            _spotlightLightX = (normalizedX * 300 - 100).clamp(-100.0, 200.0);
            _spotlightLightY = (normalizedY * 300 - 100).clamp(-100.0, 200.0);
            _spotlightLightZ = (depthValue * 300 - 100).clamp(-100.0, 200.0);
          } else {
            // Default to target mode
            _spotlightTargetX = normalizedX;
            _spotlightTargetY = normalizedY;
            _spotlightTargetZ = depthValue.clamp(0.0, 1.0);
            // If light position not set, set default
            if (_spotlightLightX == 0.0 && _spotlightLightY == 0.0 && _spotlightLightZ == 0.0) {
              _spotlightLightX = 0.0;
              _spotlightLightY = 0.0;
              _spotlightLightZ = 0.0;
            }
          }
        } else if (_selectedLightingOption == 'Area Spotlighting') {
          // Area Spotlighting: Set position like old implementation
          _areaSpotlightXPosition = normalizedX;
          _areaSpotlightYPosition = normalizedY;
          _areaSpotlightDepthPosition = depthValue.clamp(0.0, 1.0);
        }
      });

      // Apply spotlight immediately
      if (_selectedLightingOption == 'Cone Spotlight') {
        _spotlightDebounceTimer?.cancel();
        _spotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
          if (mounted) {
            _applyLightingMask();
          }
        });
      } else if (_selectedLightingOption == 'Area Spotlighting') {
        _areaSpotlightDebounceTimer?.cancel();
        _areaSpotlightDebounceTimer = Timer(const Duration(milliseconds: 200), () {
          if (mounted) {
            _applyLightingMask();
          }
        });
      }
    } else {
      print("❌ Invalid depth index: $depthIndex (out of range)");
    }
  }

  void _onStarTap() {
    setState(() {
      _isPillNavExpanded = !_isPillNavExpanded;
    });
  }

  void _onTabTap(NavTab? tab) {
    if (tab == NavTab.spatialEdit && widget.selectedTab == NavTab.spatialEdit) {
      // If clicking Spatial Edit when already selected, collapse
      setState(() {
        _isPillNavExpanded = false;
      });
    } else {
      // Otherwise, pass to parent
      widget.onTabTap?.call(tab);
    }
  }

  void _onModeChanged(SpatialMode mode) {
    setState(() {
      _currentMode = mode;
      if (mode == SpatialMode.lighting) {
        // Don't change state if already in lighting mode
        if (_activeFeatureName != 'Lighting' && _activeFeatureName != 'Spatial Edit') {
          _selectedFeature = EditFeature.lighting;
          _activeFeatureName = 'Lighting';
          _isLightingSubLevel = true;
        }
      }
    });
  }

  /// Callback when lighting option selection changes
  void _onLightingOptionChanged(String? option) {
    // Check for unsaved changes before switching
    if (_isFeatureActive && _hasUnsavedChanges && _activeFeatureName != null) {
      // Auto-revert unsaved changes when switching features
      _revertToSavedState();
    }

    setState(() {
      _selectedLightingOption = option;
      // Initialize zone lighting mode when selected
      if (option == 'Zone Lighting') {
        _zoneLightingMode = 'config';
        _selectedZoneRegion = null;
      } else {
        _zoneLightingMode = null;
        _selectedZoneRegion = null;
      }

      // Update active feature name when option is selected
      if (option != null) {
        _isFeatureActive = true;
        _activeFeatureName = option; // Show specific lighting option name
        _isPillNavExpanded = false; // Hide navbar
        _isLightingSubLevel = true; // Keep lighting sub-level active
      } else {
        // Go back to Lighting level (not Spatial Edit level)
        _isFeatureActive = true;
        _activeFeatureName = 'Lighting';
        _isPillNavExpanded = false; // Keep navbar hidden
        _isLightingSubLevel = true; // Still in lighting sub-level
      }
    });

    // Apply mask when option is selected (with current intensity values)
    // For Zone Lighting, show visualization immediately in config mode
    if (option != null &&
        widget.imageState.selectedImage != null &&
        option != 'Drag and Drop') {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted) {
          if (option == 'Zone Lighting' && _zoneLightingMode == 'config') {
            // Pre-load depth map when Zone Lighting is selected to enable tap functionality
            if (_cachedDepthMap == null) {
              try {
                _cachedDepthMap = await estimateDepth(
                  widget.imageState.selectedImage!.path,
                  useCache: true,
                );
                final image = await decodeImageFile(
                  widget.imageState.selectedImage!,
                );
                if (image != null) {
                  _cachedImageWidth = image.width;
                  _cachedImageHeight = image.height;
                }
              } catch (e) {
                print("Error pre-loading depth map: $e");
              }
            }
            // Show visualization immediately when Zone Lighting is selected
            _applyLightingMask();
          } else if (option != 'Zone Lighting') {
            // For other options, apply mask normally
            _applyLightingMask();
          }
        }
      });
    }
  }

  /// Get current parameters for active feature
  Map<String, dynamic> _getCurrentFeatureParameters() {
    if (_activeFeatureName == null) return {};

    switch (_activeFeatureName) {
      case 'Tunnel Lighting':
        return {
          'tunnelTargetDepth': _tunnelTargetDepth,
          'tunnelIntensity': _tunnelIntensity,
          'tunnelBeamWidth': _tunnelBeamWidth,
          'tunnelBeamSoftness': _tunnelBeamSoftness,
          'tunnelAmbient': _tunnelAmbient,
        };
      case 'Cone Spotlight':
        return {
          'spotlightTargetX': _spotlightTargetX,
          'spotlightTargetY': _spotlightTargetY,
          'spotlightTargetZ': _spotlightTargetZ,
          'spotlightLightX': _spotlightLightX,
          'spotlightLightY': _spotlightLightY,
          'spotlightLightZ': _spotlightLightZ,
          'spotlightConeAngle': _spotlightConeAngle,
          'spotlightIntensity': _spotlightIntensity,
          'spotlightBackgroundIntensity': _spotlightBackgroundIntensity,
          'spotlightFalloff': _spotlightFalloff,
          'spotlightTapMode': _spotlightTapMode,
        };
      case 'Area Spotlighting':
        return {
          'areaSpotlightXPosition': _areaSpotlightXPosition,
          'areaSpotlightYPosition': _areaSpotlightYPosition,
          'areaSpotlightDepthPosition': _areaSpotlightDepthPosition,
          'areaSpotlightSpread': _areaSpotlightSpread,
          'areaSpotlightDepthTolerance': _areaSpotlightDepthTolerance,
          'areaSpotlightEdgeBlur': _areaSpotlightEdgeBlur,
          'areaSpotlightIntensity': _areaSpotlightIntensity,
          'areaSpotlightBackgroundIntensity': _areaSpotlightBackgroundIntensity,
          'areaSpotlightFalloff': _areaSpotlightFalloff,
        };
      case 'Zone Lighting':
        return {
          'zoneLightingMode': _zoneLightingMode,
          'zoneCenter': _zoneCenter,
          'zoneBandwidth': _zoneBandwidth,
          'zoneAngle': _zoneAngle,
          'zoneTapX': _zoneTapX,
          'zoneTapY': _zoneTapY,
          'selectedZoneRegion': _selectedZoneRegion,
          'zoneAdjustments': Map<String, Map<String, double>>.from(
            _zoneAdjustments.map((key, value) => MapEntry(
                  key,
                  Map<String, double>.from(value),
                )),
          ),
        };
      default:
        return {};
    }
  }

  /// Save current feature state
  void _saveCurrentFeatureState() {
    if (_activeFeatureName == null) return;

    final currentParams = _getCurrentFeatureParameters();
    final processedImage = widget.imageState.processedImage;

    // Save to cache
    _featureStateCache.saveState(
      featureName: _activeFeatureName!,
      processedImage: processedImage,
      parameters: currentParams,
    );

    // Update saved image reference
    if (processedImage != null) {
      _savedProcessedImage = processedImage;
    }

    // Mark as saved
    setState(() {
      _hasUnsavedChanges = false;
    });

    print('[FeatureState] Saved state for $_activeFeatureName');
  }

  /// Revert to saved state
  void _revertToSavedState() {
    if (_activeFeatureName == null) return;

    final savedParams = _featureStateCache.loadState(_activeFeatureName!);
    if (savedParams == null) {
      // No saved state, reset to defaults
      _resetFeatureToDefaults();
      setState(() {
        _hasUnsavedChanges = false;
      });
      return;
    }

    // Restore parameters
    _restoreFeatureParameters(savedParams);

    // Restore image
    final savedImage = _featureStateCache.getSavedImage();
    if (savedImage != null && savedImage.existsSync()) {
      widget.imageState.setProcessedImage(savedImage);
      _savedProcessedImage = savedImage;
    } else {
      // If no saved image, revert to original
      widget.imageState.setProcessedImage(null);
      _savedProcessedImage = null;
    }

    // Re-apply saved parameters to regenerate image (only for lighting features)
    if (widget.imageState.selectedImage != null &&
        (_activeFeatureName == 'Tunnel Lighting' ||
         _activeFeatureName == 'Cone Spotlight' ||
         _activeFeatureName == 'Area Spotlighting' ||
         _activeFeatureName == 'Zone Lighting')) {
      _applyLightingMask();
    }

    setState(() {
      _hasUnsavedChanges = false;
    });

    print('[FeatureState] Reverted to saved state for $_activeFeatureName');
  }

  /// Reset feature to default values
  void _resetFeatureToDefaults() {
    switch (_activeFeatureName) {
      case 'Tunnel Lighting':
        _tunnelTargetDepth = 0.5;
        _tunnelIntensity = 1.0;
        _tunnelBeamWidth = 0.2;
        _tunnelBeamSoftness = 5.0;
        _tunnelAmbient = 0.2;
        break;
      case 'Cone Spotlight':
        _spotlightTargetX = null;
        _spotlightTargetY = null;
        _spotlightTargetZ = null;
        _spotlightLightX = 0.0;
        _spotlightLightY = 0.0;
        _spotlightLightZ = 0.0;
        _spotlightConeAngle = 30.0;
        _spotlightIntensity = 1.5;
        _spotlightBackgroundIntensity = 0.5;
        _spotlightFalloff = 1.0;
        _spotlightTapMode = null;
        break;
      case 'Area Spotlighting':
        _areaSpotlightXPosition = null;
        _areaSpotlightYPosition = null;
        _areaSpotlightDepthPosition = null;
        _areaSpotlightSpread = 0.4;
        _areaSpotlightDepthTolerance = 0.25;
        _areaSpotlightEdgeBlur = 0.8;
        _areaSpotlightIntensity = 2.0;
        _areaSpotlightBackgroundIntensity = 0.3;
        _areaSpotlightFalloff = 1.5;
        break;
      case 'Zone Lighting':
        _zoneLightingMode = 'config';
        _zoneCenter = 0.5;
        _zoneBandwidth = 0.3;
        _zoneAngle = 0.0;
        _zoneTapX = null;
        _zoneTapY = null;
        _selectedZoneRegion = null;
        _zoneAdjustments = {
          'center': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
          'far': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
          'near': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
        };
        break;
    }
  }

  /// Restore feature parameters from saved state
  void _restoreFeatureParameters(Map<String, dynamic> savedParams) {
    switch (_activeFeatureName) {
      case 'Tunnel Lighting':
        _tunnelTargetDepth = savedParams['tunnelTargetDepth'] ?? 0.5;
        _tunnelIntensity = savedParams['tunnelIntensity'] ?? 1.0;
        _tunnelBeamWidth = savedParams['tunnelBeamWidth'] ?? 0.2;
        _tunnelBeamSoftness = savedParams['tunnelBeamSoftness'] ?? 5.0;
        _tunnelAmbient = savedParams['tunnelAmbient'] ?? 0.2;
        break;
      case 'Cone Spotlight':
        _spotlightTargetX = savedParams['spotlightTargetX'];
        _spotlightTargetY = savedParams['spotlightTargetY'];
        _spotlightTargetZ = savedParams['spotlightTargetZ'];
        _spotlightLightX = savedParams['spotlightLightX'] ?? 0.0;
        _spotlightLightY = savedParams['spotlightLightY'] ?? 0.0;
        _spotlightLightZ = savedParams['spotlightLightZ'] ?? 0.0;
        _spotlightConeAngle = savedParams['spotlightConeAngle'] ?? 30.0;
        _spotlightIntensity = savedParams['spotlightIntensity'] ?? 1.5;
        _spotlightBackgroundIntensity = savedParams['spotlightBackgroundIntensity'] ?? 0.5;
        _spotlightFalloff = savedParams['spotlightFalloff'] ?? 1.0;
        _spotlightTapMode = savedParams['spotlightTapMode'];
        break;
      case 'Area Spotlighting':
        _areaSpotlightXPosition = savedParams['areaSpotlightXPosition'];
        _areaSpotlightYPosition = savedParams['areaSpotlightYPosition'];
        _areaSpotlightDepthPosition = savedParams['areaSpotlightDepthPosition'];
        _areaSpotlightSpread = savedParams['areaSpotlightSpread'] ?? 0.4;
        _areaSpotlightDepthTolerance = savedParams['areaSpotlightDepthTolerance'] ?? 0.25;
        _areaSpotlightEdgeBlur = savedParams['areaSpotlightEdgeBlur'] ?? 0.8;
        _areaSpotlightIntensity = savedParams['areaSpotlightIntensity'] ?? 2.0;
        _areaSpotlightBackgroundIntensity = savedParams['areaSpotlightBackgroundIntensity'] ?? 0.3;
        _areaSpotlightFalloff = savedParams['areaSpotlightFalloff'] ?? 1.5;
        break;
      case 'Zone Lighting':
        _zoneLightingMode = savedParams['zoneLightingMode'] ?? 'config';
        _zoneCenter = savedParams['zoneCenter'] ?? 0.5;
        _zoneBandwidth = savedParams['zoneBandwidth'] ?? 0.3;
        _zoneAngle = savedParams['zoneAngle'] ?? 0.0;
        _zoneTapX = savedParams['zoneTapX'];
        _zoneTapY = savedParams['zoneTapY'];
        _selectedZoneRegion = savedParams['selectedZoneRegion'];
        if (savedParams['zoneAdjustments'] != null) {
          _zoneAdjustments = Map<String, Map<String, double>>.from(
            (savedParams['zoneAdjustments'] as Map).map((key, value) => MapEntry(
                  key.toString(),
                  Map<String, double>.from(value as Map),
                )),
          );
        }
        break;
    }
  }

  /// Helper method to update unsaved changes flag after parameter changes
  void _updateUnsavedChangesFlag() {
    if (mounted) {
      setState(() {
        _hasUnsavedChanges = _checkForUnsavedChanges();
      });
    }
  }

  /// Check if there are unsaved changes
  bool _checkForUnsavedChanges() {
    if (_activeFeatureName == null) return false;

    final currentParams = _getCurrentFeatureParameters();
    final hasParamChanges = _featureStateCache.hasUnsavedChanges(
      featureName: _activeFeatureName!,
      currentParameters: currentParams,
    );

    // Check if processed image has changed
    final currentProcessedImage = widget.imageState.processedImage;
    final savedImage = _featureStateCache.getSavedImage();
    final hasImageChanges = currentProcessedImage != savedImage;

    return hasParamChanges || hasImageChanges;
  }

  /// Handle feature cancel (revert and deactivate)
  void _onFeatureCancel() {
    // Discard uncommitted changes by reverting to committed base
    if (widget.imageState.processedImage != null) {
      widget.imageState.setProcessedImage(null);
      setState(() {
        _hasUnsavedChanges = false;
      });
    }
    
    // Navigate back through hierarchy:
    // Level 3 (specific lighting option) -> Level 2 (Lighting sub-options)
    // Level 2 (Lighting sub-options) -> Level 1 (Spatial Edit)
    // Level 2 (Move/Remove) -> Level 1 (Spatial Edit)
    // Level 1 (Spatial Edit) -> Exit to navbar
    
    if (_selectedLightingOption != null) {
      // At specific lighting option level, go back to Lighting sub-level
      setState(() {
        _selectedLightingOption = null;
        _activeFeatureName = 'Lighting';
        _isLightingSubLevel = true;
        _hasUnsavedChanges = false;
      });
    } else if (_isLightingSubLevel || _activeFeatureName == 'Lighting') {
      // At Lighting sub-level, go back to Spatial Edit level
      setState(() {
        _selectedLightingOption = null;
        _isLightingSubLevel = false;
        _activeFeatureName = 'Spatial Edit';
        _selectedFeature = null;
        _currentMode = SpatialMode.lighting;
        _hasUnsavedChanges = false;
      });
    } else if (_activeFeatureName == 'Spatial Edit') {
      // At Spatial Edit level, exit to navbar
      setState(() {
        _isFeatureActive = false;
        _activeFeatureName = null;
        _selectedFeature = null;
        _isPillNavExpanded = true; // Show navbar
        _hasUnsavedChanges = false;
      });
      // Navigate back to editor screen
      widget.onBack?.call();
    }
  }

  /// Handle feature save
  void _onFeatureSave() async {
    // Save to feature cache
    _saveCurrentFeatureState();
    
    // Commit processed image to base (makes it the new selectedImage)
    if (widget.imageState.processedImage != null) {
      widget.imageState.commitProcessedImageAsBase(clearHistory: true);
      
      // Update saved image reference to match new base
      _savedProcessedImage = widget.imageState.selectedImage;
      
      // Show feedback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Edit saved and committed!'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
    
    setState(() {
      _hasUnsavedChanges = false;
    });
  }

  /// Handle feature button tap (Lighting, Move, Remove)
  void _onFeatureButtonTap(EditFeature feature) {
    // Check for unsaved changes before switching
    if (_isFeatureActive && _hasUnsavedChanges && _activeFeatureName != null) {
      // Auto-revert unsaved changes when switching features
      _revertToSavedState();
    }

    setState(() {
      _selectedFeature = feature;
      
      switch (feature) {
        case EditFeature.lighting:
          _currentMode = SpatialMode.lighting;
          _activeFeatureName = 'Lighting';
          _isLightingSubLevel = true;
          _isFeatureActive = true;
          _isPillNavExpanded = false; // Hide navbar
          _selectedLightingOption = null; // Clear any previously selected option
          _activeSubScreen = null; // Clear sub-screen
          break;
        case EditFeature.move:
          _activeFeatureName = 'Move';
          _isLightingSubLevel = false;
          _isFeatureActive = true;
          _isPillNavExpanded = false; // Hide navbar
          _activeSubScreen = MoveScreen(
            selectedTab: widget.selectedTab,
            imageState: widget.imageState,
            onTabTap: widget.onTabTap,
            onSearchTap: widget.onSearchTap,
            onBack: () {
              setState(() {
                _activeSubScreen = null;
                _activeFeatureName = 'Spatial Edit';
                _selectedFeature = null;
                _isLightingSubLevel = false;
                _hasUnsavedChanges = false;
              });
            },
            isAgentMode: widget.isAgentMode,
            agentStepParams: widget.agentStepParams,
            agentToolId: widget.agentToolId,
            onAgentNext: widget.onAgentNext,
            onAgentSkip: widget.onAgentSkip,
            onAgentPrevious: widget.onAgentPrevious,
            onExitAgentMode: widget.onExitAgentMode,
            onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
          );
          break;
        case EditFeature.remove:
          _activeFeatureName = 'Remove';
          _isLightingSubLevel = false;
          _isFeatureActive = true;
          _isPillNavExpanded = false; // Hide navbar
          _activeSubScreen = RemoveScreen(
            selectedTab: widget.selectedTab,
            imageState: widget.imageState,
            onTabTap: widget.onTabTap,
            onSearchTap: widget.onSearchTap,
            onBack: () {
              setState(() {
                _activeSubScreen = null;
                _activeFeatureName = 'Spatial Edit';
                _selectedFeature = null;
                _isLightingSubLevel = false;
                _hasUnsavedChanges = false;
              });
            },
            isAgentMode: widget.isAgentMode,
            agentStepParams: widget.agentStepParams,
            agentToolId: widget.agentToolId,
            onAgentNext: widget.onAgentNext,
            onAgentSkip: widget.onAgentSkip,
            onAgentPrevious: widget.onAgentPrevious,
            onExitAgentMode: widget.onExitAgentMode,
            onExitAgentModeWithReset: widget.onExitAgentModeWithReset,
          );
          break;
      }
    });
  }

  // Zone lighting handlers
  void _onZoneBandwidthChanged(double value) {
    setState(() {
      _zoneBandwidth = value;
    });
    // Apply debounce delay of 0.2 seconds
    _zoneLightingDebounceTimer?.cancel();
    _zoneLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Zone Lighting' &&
          _zoneLightingMode == 'config') {
        _applyLightingMask();
      }
    });
  }

  void _onZoneAngleChanged(double angle) {
    setState(() {
      _zoneAngle = angle;
    });
    // Apply debounce delay of 0.2 seconds
    _zoneLightingDebounceTimer?.cancel();
    _zoneLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Zone Lighting' &&
          _zoneLightingMode == 'config') {
        _applyLightingMask();
      }
    });
  }

  void _onZoneConfigConfirmed() {
    setState(() {
      _zoneLightingMode = 'region_selection';
      // DON'T reset angle - preserve rotation when moving to adjustment
      // _zoneAngle = 0.0; // REMOVED - preserve angle
    });
    // Clear visualization by resetting to original image
    if (widget.imageState.selectedImage != null) {
      widget.imageState.setProcessedImage(null);
      setState(() {});
    }
  }

  void _onZoneRegionSelected(String region) {
    setState(() {
      _selectedZoneRegion = region;
      _zoneLightingMode = 'adjusting';
    });
  }

  void _onZoneAdjustmentChanged(String adjustmentType, double value) {
    if (_selectedZoneRegion == null) return;

    setState(() {
      _zoneAdjustments[_selectedZoneRegion]![adjustmentType] = value;
    });

    _zoneLightingDebounceTimer?.cancel();
    _zoneLightingDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (mounted &&
          _selectedLightingOption == 'Zone Lighting' &&
          _zoneLightingMode == 'adjusting') {
        _applyLightingMask();
      }
    });
  }

  void _onZoneBackToRegions() {
    setState(() {
      _zoneLightingMode = 'region_selection';
      _selectedZoneRegion = null;
    });
  }

  // Remove and Move methods have been moved to separate screens (remove_screen.dart and move_screen.dart)
  // All remove/move methods above have been moved to separate screens

  @override
  void initState() {
    super.initState();
    // Activate feature when screen is shown (main tab selected)
    _isFeatureActive = true;
    _activeFeatureName = 'Spatial Edit';
    _isPillNavExpanded = false; // Hide navbar
    // Store the original image when screen first loads
    _originalImage = widget.imageState.selectedImage;
    // Initialize SAM service
    _samService.initialize();
    // Initialize SAM session for the current image if available
    if (widget.imageState.selectedImage != null) {
      _initializeSAMSession();
      // Restore EXIF state if available
      _restoreStateFromExif();
    }
    // Listen for image state changes
    widget.imageState.addListener(_onImageStateChanged);
    _applyAgentDefaults();
  }

  @override
  void didUpdateWidget(covariant SpatialScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAgentMode &&
        (oldWidget.agentToolId != widget.agentToolId ||
            oldWidget.agentStepParams != widget.agentStepParams)) {
      _applyAgentDefaults(shouldRebuild: true);
    }
  }

  /// Restore state from loaded EXIF edit state
  void _restoreStateFromExif() {
    final loadedState = widget.imageState.loadedEditState;
    if (loadedState == null) {
      print('[SpatialScreen] No EXIF state to restore');
      return;
    }

    print('[SpatialScreen] Restoring state from EXIF...');
    
    setState(() {
      // Restore Cone Spotlight state
      if (loadedState.spotlight != null) {
        final spotlight = loadedState.spotlight!;
        _spotlightTargetX = spotlight.targetX;
        _spotlightTargetY = spotlight.targetY;
        _spotlightTargetZ = spotlight.targetZ;
        _spotlightLightX = spotlight.lightX;
        _spotlightLightY = spotlight.lightY;
        _spotlightLightZ = spotlight.lightZ;
        _spotlightConeAngle = spotlight.coneAngle;
        _spotlightIntensity = spotlight.intensity;
        _spotlightBackgroundIntensity = spotlight.backgroundIntensity;
        _spotlightFalloff = spotlight.falloff;
        _spotlightTapMode = spotlight.tapMode;
        _selectedLightingOption = 'Cone Spotlight';
        print('   ✅ Cone Spotlight state restored');
      }

      // Restore Area Spotlighting state
      if (loadedState.areaSpotlight != null) {
        final areaSpotlight = loadedState.areaSpotlight!;
        _areaSpotlightXPosition = areaSpotlight.xPosition;
        _areaSpotlightYPosition = areaSpotlight.yPosition;
        _areaSpotlightDepthPosition = areaSpotlight.depthPosition;
        _areaSpotlightSpread = areaSpotlight.spread;
        _areaSpotlightDepthTolerance = areaSpotlight.depthTolerance;
        _areaSpotlightEdgeBlur = areaSpotlight.edgeBlur;
        _areaSpotlightIntensity = areaSpotlight.intensity;
        _areaSpotlightBackgroundIntensity = areaSpotlight.backgroundIntensity;
        _areaSpotlightFalloff = areaSpotlight.falloff;
        _selectedLightingOption = 'Area Spotlighting';
        print('   ✅ Area Spotlighting state restored');
      }

      // Restore Tunnel Lighting state
      if (loadedState.tunnelLighting != null) {
        final tunnel = loadedState.tunnelLighting!;
        _tunnelTargetDepth = tunnel.targetDepth;
        _tunnelIntensity = tunnel.intensity;
        _tunnelBeamWidth = tunnel.beamWidth;
        _tunnelBeamSoftness = tunnel.beamSoftness;
        _tunnelAmbient = tunnel.ambient;
        _selectedLightingOption = 'Tunnel Lighting';
        print('   ✅ Tunnel Lighting state restored');
      }

      // Restore Zone Lighting state
      if (loadedState.zoneLighting != null) {
        final zone = loadedState.zoneLighting!;
        _zoneCenter = zone.center;
        _zoneBandwidth = zone.bandwidth;
        _zoneAngle = zone.angle ?? 0.0;
        _zoneTapX = zone.tapX;
        _zoneTapY = zone.tapY;
        _zoneAdjustments = zone.adjustments;
        _zoneLightingMode = zone.mode;
        _selectedZoneRegion = zone.selectedRegion;
        _selectedLightingOption = 'Zone Lighting';
        print('   ✅ Zone Lighting state restored');
      }

      // Restore Focus state (if focus mode is implemented)
      if (loadedState.focus != null) {
        // Focus state restoration would go here if focus mode is implemented
        print('   ℹ️  Focus state found but not yet implemented for restoration');
      }
    });

    // If a lighting option was restored, apply it
    if (_selectedLightingOption != null) {
      print('[SpatialScreen] Applying restored lighting: $_selectedLightingOption');
      // Trigger apply to show the restored effect
      Future.microtask(() => _applyLightingMask());
    }

    print('[SpatialScreen] ✅ State restoration complete');
  }

  /// Initialize SAM session for the current image (called once per image)
  /// This is a backup initialization - primary initialization happens in ImageState
  /// when the user uploads an image. Uses the same file path to leverage
  /// SamService's caching and avoid redundant re-initialization.
  Future<void> _initializeSAMSession() async {
    if (widget.imageState.selectedImage == null) return;

    try {
      // Initialize SAM session using the same file path as ImageState
      // SamService will return early if already initialized with this image
      await _samService.initSession(widget.imageState.selectedImage!);
    } catch (e) {
      print('[Spatial] Error initializing SAM session: $e');
      // Don't throw - allow user to continue even if SAM init fails
    }
  }

  void _onImageStateChanged() {
    // Update original image reference if selected image changes
    if (widget.imageState.selectedImage != _originalImage) {
      setState(() {
        _originalImage = widget.imageState.selectedImage;
        _isShowingOriginal = false; // Reset preview state
      });
      // Initialize SAM session for new image
      _initializeSAMSession();
      // Restore EXIF state if available
      _restoreStateFromExif();
    }
    // Also check if EXIF state was just loaded (even if image didn't change)
    if (widget.imageState.loadedEditState != null && _selectedLightingOption == null) {
      _restoreStateFromExif();
    }
  }

  @override
  void dispose() {
    // Cancel any pending timers
    _tunnelLightingDebounceTimer?.cancel();
    _spotlightDebounceTimer?.cancel();
    _zoneLightingDebounceTimer?.cancel();
    // Remove image state listener
    widget.imageState.removeListener(_onImageStateChanged);
    super.dispose();
  }

  /// Save current image to gallery with watermark and EXIF metadata
  Future<void> _saveImageToGallery() async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🔄 [SPATIAL SCREEN] Save to gallery triggered!');
    print('═══════════════════════════════════════════════════════════');
    
    final imageToSave =
        widget.imageState.processedImage ??
        widget.imageState.selectedImage;

    if (imageToSave == null) {
      print('[SPATIAL SCREEN] ❌ No image to save!');
      return;
    }

    print('[SPATIAL SCREEN] Image to save: ${imageToSave.path}');
    print('[SPATIAL SCREEN] File exists: ${await imageToSave.exists()}');

    try {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Watermarking and saving image...'),
            duration: Duration(seconds: 1),
          ),
        );
      }

      final editState = _buildEditState();
      print('[SPATIAL SCREEN] Edit state built: ${editState != null}');
      
      print('[SPATIAL SCREEN] Calling ExifSaveService.saveImageWithExif...');
      final result = await ExifSaveService.saveImageWithExif(
        imageFile: imageToSave,
        editState: editState,
        applyWatermark: true,
        imageState: widget.imageState,
      );

      print('[SPATIAL SCREEN] Save result received: ${result['isSuccess']}');

      if (mounted) {
        if (result['isSuccess'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Image saved to gallery!'),
              duration: Duration(seconds: 2),
            ),
          );
          print('[SPATIAL SCREEN] ✅ Save successful!');
          print('[SPATIAL SCREEN] Note: Saved images will appear in Recent Projects when you return to home screen');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save image: ${result['error'] ?? 'Unknown error'}'),
              duration: const Duration(seconds: 2),
            ),
          );
          print('[SPATIAL SCREEN] ❌ Save failed: ${result['error']}');
        }
      }
    } catch (e, stackTrace) {
      print('[SPATIAL SCREEN] ❌ Exception during save: $e');
      print('[SPATIAL SCREEN] Stack trace: $stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving image: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    // Show sub-screen if active (Remove or Move)
    if (_activeSubScreen != null) {
      return _activeSubScreen!;
    }

    return EditorGradientBackground(
      child: SafeArea(
        child: Column(
        children: [
          // Editor header with back, undo, redo, save (shown in both modes)
          EditorHeader(
            imageState: widget.imageState,
            onBack: widget.onBack,
            onSave: _onFeatureSave,
            onSaveToGallery: _saveImageToGallery,
            isSaveEnabled: true,
            isAgentMode: widget.isAgentMode,
            onExitAgentMode: widget.onExitAgentMode,
          ),
          // Agent plan stepper below the header (only in agent mode after planning)
          if (widget.isAgentMode)
            const AgentPlanStepper(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            ),
          // Main canvas area
          Expanded(
            child: Center(
              child: Hero(
                tag: 'editor_image_hero',
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.whiteBackground,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ListenableBuilder(
                      listenable: widget.imageState,
                      builder: (context, _) {
                        if (_isProcessing) {
                          return Container(
                            width: double.infinity,
                            height: 300,
                            color: colors.panel,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const LottieLoadingWidget(
                                  width: 60,
                                  height: 60,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Processing ${_getSubtitle().toLowerCase()} mask...',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                    color: colors.muted,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        // Show original image on long press, otherwise show saved/processed/current image
                        final imageToShow = _isShowingOriginal && _originalImage != null
                            ? _originalImage!
                            : (_savedProcessedImage != null && _savedProcessedImage!.existsSync()
                                ? _savedProcessedImage!
                                : (widget.imageState.processedImage ??
                                      widget.imageState.selectedImage));

                        if (imageToShow != null) {
                          return GestureDetector(
                            key: _imageKey,
                            onTapDown: _onImageTap,
                            onLongPressStart: (details) {
                              if (_originalImage != null) {
                                setState(() {
                                  _isShowingOriginal = true;
                                });
                              }
                            },
                            onLongPressEnd: (details) {
                              setState(() {
                                _isShowingOriginal = false;
                              });
                            },
                            child: Stack(
                              children: [
                                ImageDisplay(
                                  imageFile: imageToShow,
                                  fit: BoxFit.cover,
                                  imageKey: ValueKey(
                                    '${imageToShow.path}_$_isShowingOriginal',
                                  ), // Force reload when switching
                                ),
                                // Show "Original Image" heading when long pressing
                                if (_isShowingOriginal)
                                  Positioned(
                                    top: 12,
                                    left: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.6,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        'Original Image',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w500,
                                              fontSize: 12,
                                            ),
                                      ),
                                    ),
                                  ),
                                // Ripple effect overlay
                                if (_showRipple && _ripplePosition != null)
                                  RippleEffect(
                                    position: _ripplePosition!,
                                    color: Colors.white,
                                    maxRadius: 40.0,
                                    duration: const Duration(milliseconds: 600),
                                  ),
                              ],
                            ),
                          );
                        }

                        return ImageDisplay(
                          assetPath: 'assets/placeholder.jpg',
                          fit: BoxFit.cover,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Edit Feature Row (Lighting, Move, Remove) - shown at Spatial Edit level
          // Only show when at Spatial Edit level, not when a subfeature is directly selected
          if (_activeFeatureName == 'Spatial Edit')
            EditFeatureRow(
              selectedFeature: _selectedFeature,
              onFeatureTap: _onFeatureButtonTap,
            ),
          // Edit Options Row (Lighting sub-options) - shown when Lighting is selected
          if (_isLightingSubLevel && _selectedLightingOption == null)
            SpatialEditOptionsRow(
              mode: _currentMode,
              selectedOption: _selectedLightingOption,
              onOptionTap: (option) {
                _onLightingOptionChanged(
                  option == _selectedLightingOption ? null : option,
                );
              },
            ),
          // Lighting Control Sliders
          if (_currentMode == SpatialMode.lighting)
            LightingSliders(
              selectedLightingOption: _selectedLightingOption,
              currentMode: _currentMode,
              tunnelTargetDepth: _tunnelTargetDepth,
              tunnelIntensity: _tunnelIntensity,
              tunnelBeamWidth: _tunnelBeamWidth,
              tunnelBeamSoftness: _tunnelBeamSoftness,
              tunnelAmbient: _tunnelAmbient,
              onTunnelTargetDepthChanged: _onTunnelTargetDepthChanged,
              onTunnelIntensityChanged: _onTunnelIntensityChanged,
              onTunnelBeamWidthChanged: _onTunnelBeamWidthChanged,
              onTunnelBeamSoftnessChanged: _onTunnelBeamSoftnessChanged,
              onTunnelAmbientChanged: _onTunnelAmbientChanged,
              // Cone Spotlight parameters
              spotlightTargetX: _spotlightTargetX,
              spotlightLightX: _spotlightLightX,
              spotlightLightY: _spotlightLightY,
              spotlightLightZ: _spotlightLightZ,
              spotlightConeAngle: _spotlightConeAngle,
              spotlightIntensity: _spotlightIntensity,
              spotlightBackgroundIntensity: _spotlightBackgroundIntensity,
              spotlightFalloff: _spotlightFalloff,
              spotlightTapMode: _spotlightTapMode,
              onSpotlightConeAngleChanged: _onSpotlightConeAngleChanged,
              onSpotlightLightXChanged: _onSpotlightLightXChanged,
              onSpotlightLightYChanged: _onSpotlightLightYChanged,
              onSpotlightLightZChanged: _onSpotlightLightZChanged,
              onSpotlightIntensityChanged: _onSpotlightIntensityChanged,
              onSpotlightBackgroundIntensityChanged:
                  _onSpotlightBackgroundIntensityChanged,
              onSpotlightFalloffChanged: _onSpotlightFalloffChanged,
              onSpotlightTapModeChanged: _onSpotlightTapModeChanged,
              // Area Spotlighting parameters
              areaSpotlightXPosition: _areaSpotlightXPosition,
              areaSpotlightSpread: _areaSpotlightSpread,
              areaSpotlightDepthTolerance: _areaSpotlightDepthTolerance,
              areaSpotlightEdgeBlur: _areaSpotlightEdgeBlur,
              areaSpotlightIntensity: _areaSpotlightIntensity,
              areaSpotlightBackgroundIntensity: _areaSpotlightBackgroundIntensity,
              areaSpotlightFalloff: _areaSpotlightFalloff,
              onAreaSpotlightSpreadChanged: _onAreaSpotlightSpreadChanged,
              onAreaSpotlightDepthToleranceChanged:
                  _onAreaSpotlightDepthToleranceChanged,
              onAreaSpotlightEdgeBlurChanged: _onAreaSpotlightEdgeBlurChanged,
              onAreaSpotlightIntensityChanged: _onAreaSpotlightIntensityChanged,
              onAreaSpotlightBackgroundIntensityChanged:
                  _onAreaSpotlightBackgroundIntensityChanged,
              onAreaSpotlightFalloffChanged: _onAreaSpotlightFalloffChanged,
              zoneLightingMode: _zoneLightingMode,
              zoneCenter: _zoneCenter,
              zoneBandwidth: _zoneBandwidth,
              zoneAngle: _zoneAngle,
              selectedZoneRegion: _selectedZoneRegion,
              zoneAdjustments: _zoneAdjustments,
              onZoneBandwidthChanged: _onZoneBandwidthChanged,
              onZoneAngleChanged: _onZoneAngleChanged,
              onZoneConfigConfirmed: _onZoneConfigConfirmed,
              onZoneRegionSelected: _onZoneRegionSelected,
              onZoneAdjustmentChanged: _onZoneAdjustmentChanged,
              onZoneBackToRegions: _onZoneBackToRegions,
            ),
          // Bottom navigation with Lighting, Focus, and Drag and Drop pills (hidden when feature is active)
          if (!_isFeatureActive && !widget.isAgentMode)
            SpatialNavigation(
              selectedTab: widget.selectedTab,
              currentMode: _currentMode,
              isPillNavExpanded: _isPillNavExpanded,
              onTabTap: _onTabTap,
              onSearchTap: widget.onSearchTap,
              onStarTap: _onStarTap,
              onModeChanged: _onModeChanged,
            ),
          // Feature Action Bar (shown when feature is active, but not for sub-screens or agent mode)
          if (_isFeatureActive &&
              _activeFeatureName != null &&
              _activeSubScreen == null &&
              !widget.isAgentMode)
            FeatureActionBar(
              featureName: _selectedLightingOption != null
                  ? _selectedLightingOption!
                  : _activeFeatureName!,
              onSave: _onFeatureSave,
              onCancel: _onFeatureCancel,
              hasUnsavedChanges: _hasUnsavedChanges,
              isSaveEnabled: true,
            ),
          // Agent bottom navigation (back/next arrows) - only in agent mode
          if (widget.isAgentMode)
            AgentBottomNav(
              onNext: widget.onAgentNext,
              onBack: widget.onAgentPrevious,
              isBusy: _isProcessing,
            ),
        ],
      ),
      ),
    );
  }
}

class _ImagePainter extends CustomPainter {
  final ui.Image image;

  _ImagePainter(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    final imageAspectRatio = image.width / image.height;
    final displayAspectRatio = size.width / size.height;

    double displayedWidth, displayedHeight, offsetX, offsetY;

    if (imageAspectRatio > displayAspectRatio) {
      displayedWidth = size.width;
      displayedHeight = size.width / imageAspectRatio;
      offsetX = 0;
      offsetY = (size.height - displayedHeight) / 2;
    } else {
      displayedHeight = size.height;
      displayedWidth = size.height * imageAspectRatio;
      offsetX = (size.width - displayedWidth) / 2;
      offsetY = 0;
    }

    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dstRect = Rect.fromLTWH(
      offsetX,
      offsetY,
      displayedWidth,
      displayedHeight,
    );

    canvas.drawImageRect(image, srcRect, dstRect, Paint());
  }

  @override
  bool shouldRepaint(_ImagePainter oldDelegate) => oldDelegate.image != image;
}

class _DrawingImagePainter extends CustomPainter {
  final ui.Image image;
  final List<Path> drawingPaths;
  final Path? currentPath;
  final File imageFile;

  _DrawingImagePainter(
    this.image,
    this.drawingPaths,
    this.currentPath,
    this.imageFile,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final imageAspectRatio = image.width / image.height;
    final displayAspectRatio = size.width / size.height;

    double displayedWidth, displayedHeight, offsetX, offsetY;

    if (imageAspectRatio > displayAspectRatio) {
      displayedWidth = size.width;
      displayedHeight = size.width / imageAspectRatio;
      offsetX = 0;
      offsetY = (size.height - displayedHeight) / 2;
    } else {
      displayedHeight = size.height;
      displayedWidth = size.height * imageAspectRatio;
      offsetX = (size.width - displayedWidth) / 2;
      offsetY = 0;
    }

    final srcRect = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dstRect = Rect.fromLTWH(
      offsetX,
      offsetY,
      displayedWidth,
      displayedHeight,
    );

    // Draw the image
    canvas.drawImageRect(image, srcRect, dstRect, Paint());

    // Draw the paths on top - filled style to show filled shapes
    final fillPaint = Paint()
      ..color = Colors.red.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill; // Fill the inside of shapes

    // Combine all paths and draw as filled
    final combinedPath = Path();
    for (final path in drawingPaths) {
      combinedPath.addPath(path, Offset.zero);
    }
    if (drawingPaths.isNotEmpty) {
      canvas.drawPath(combinedPath, fillPaint);
    }

    // Draw current path being drawn
    if (currentPath != null) {
      canvas.drawPath(currentPath!, fillPaint);
    }
    
    // Also draw stroke outline for better visibility
    final strokePaint = Paint()
      ..color = Colors.red.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    
    if (drawingPaths.isNotEmpty) {
      canvas.drawPath(combinedPath, strokePaint);
    }
    if (currentPath != null) {
      canvas.drawPath(currentPath!, strokePaint);
    }
  }

  @override
  bool shouldRepaint(_DrawingImagePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.drawingPaths != drawingPaths ||
      oldDelegate.currentPath != currentPath;
}

