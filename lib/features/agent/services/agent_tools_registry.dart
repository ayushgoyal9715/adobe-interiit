import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/models/image_state.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../magic_transfer/screens/magic_transfer_screen.dart';
import '../../spatial/screens/spatial_screen.dart';
import '../../spatial/widgets/spatial_mode_nav.dart';
import '../models/agent_tool.dart';

/// Central registry describing every tool exposed to the agent.
class AgentToolsRegistry {
  AgentToolsRegistry._();

  static final AgentToolsRegistry instance = AgentToolsRegistry._();

  final List<AgentTool> _tools = [
    AgentTool(
      id: 'remove',
      displayName: 'Remove',
      description:
          'Removes unwanted objects or elements using Draw or Mask modes.',
      paramValidator: _removeParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.remove),
      toCatalogEntry: _removeCatalogEntry,
    ),
    AgentTool(
      id: 'move',
      displayName: 'Move',
      description: 'Relocates selected objects while maintaining spatial context.',
      paramValidator: _moveParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.move),
      toCatalogEntry: _moveCatalogEntry,
    ),
    AgentTool(
      id: 'relight',
      displayName: 'Relight',
      description: 'General relighting tool. Adjusts scene lighting, spotlights, and mood using depth-aware lighting. Use specific lighting tools (tunnel_lighting, zone_lighting, cone_spotlight, area_spotlighting) for targeted lighting effects.',
      paramValidator: _relightParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.lighting),
      toCatalogEntry: _relightCatalogEntry,
    ),
    AgentTool(
      id: 'tunnel_lighting',
      displayName: 'Tunnel Lighting',
      description: 'Creates a tunnel-like lighting effect that illuminates a specific depth range in the scene. Adjusts depth, intensity, width, softness, and ambient lighting.',
      paramValidator: _tunnelLightingParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.lighting),
      toCatalogEntry: _tunnelLightingCatalogEntry,
    ),
    AgentTool(
      id: 'zone_lighting',
      displayName: 'Zone Lighting',
      description: 'Adjusts lighting in specific depth zones (center, far, near) with independent brightness, contrast, tint, and warmth controls for each zone.',
      paramValidator: _zoneLightingParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.lighting),
      toCatalogEntry: _zoneLightingCatalogEntry,
    ),
    AgentTool(
      id: 'cone_spotlight',
      displayName: 'Cone Spotlight',
      description: 'Creates a 3D cone-based spotlight effect with adjustable light position, target position, cone angle, intensity, background, and falloff.',
      paramValidator: _coneSpotlightParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.lighting),
      toCatalogEntry: _coneSpotlightCatalogEntry,
    ),
    AgentTool(
      id: 'area_spotlighting',
      displayName: 'Area Spotlighting',
      description: 'Creates a 2D Gaussian-based area spotlight effect with adjustable spread, depth, blur, intensity, background, and falloff.',
      paramValidator: _areaSpotlightingParamValidator,
      buildScreen: (context, config) =>
          _buildSpatialScreen(context, config, SpatialMode.lighting),
      toCatalogEntry: _areaSpotlightingCatalogEntry,
    ),
    AgentTool(
      id: 'recolor',
      displayName: 'Recolor',
      description: 'AI-powered colorization with optional masking.',
      paramValidator: _recolorParamValidator,
      buildScreen: _buildMagicTransferScreen,
      toCatalogEntry: _recolorCatalogEntry,
    ),
    AgentTool(
      id: 'scene_transfer',
      displayName: 'Scene Transfer',
      description: 'Transfers scene style or ambiance via text prompts or reference images, with optional masking.',
      paramValidator: _sceneTransferParamValidator,
      buildScreen: _buildMagicTransferScreen,
      toCatalogEntry: _sceneTransferCatalogEntry,
    ),
  ];

  List<AgentTool> get tools => List.unmodifiable(_tools);

  AgentTool? lookup(String id) {
    try {
      return _tools.firstWhere((tool) => tool.id == id);
    } catch (_) {
      return null;
    }
  }

  /// JSON passed to Gemini describing available tools.
  String buildToolsJsonCatalog() {
    final payload = {
      'tools': _tools.map((tool) => tool.toCatalogEntry()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  // ============================================================================
  // Parameter Validators
  // ============================================================================

  static Map<String, dynamic> _relightParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    String mode = (params['mode'] as String?) ?? 'tunnel_lighting';
    if (!['tunnel_lighting', 'cone_spotlight', 'area_spotlighting', 'zone_lighting']
        .contains(mode)) {
      mode = 'tunnel_lighting';
    }
    params['mode'] = mode;

    double clampNum(dynamic v, double min, double max, double def) {
      final d = (v is num) ? v.toDouble() : def;
      if (d.isNaN) return def;
      return d.clamp(min, max);
    }

    if (mode == 'tunnel_lighting') {
      final tunnel = Map<String, dynamic>.from(params['tunnel'] ?? {});
      tunnel['depth'] = clampNum(tunnel['depth'], 0.0, 1.0, 0.5);
      tunnel['intensity'] = clampNum(tunnel['intensity'], 0.0, 2.0, 1.0);
      tunnel['width'] = clampNum(tunnel['width'], 0.05, 0.5, 0.2);
      tunnel['softness'] = clampNum(tunnel['softness'], 1.0, 20.0, 8.0);
      tunnel['ambient'] = clampNum(tunnel['ambient'], 0.0, 1.0, 0.3);
      params['tunnel'] = tunnel;
    } else if (mode == 'cone_spotlight') {
      final cone = Map<String, dynamic>.from(params['cone'] ?? {});
      cone['coneAngle'] = clampNum(cone['coneAngle'], 10.0, 100.0, 45.0);
      cone['lightX'] = clampNum(cone['lightX'], -100.0, 200.0, 0.0);
      cone['lightY'] = clampNum(cone['lightY'], -100.0, 200.0, 0.0);
      cone['lightZ'] = clampNum(cone['lightZ'], -100.0, 200.0, 50.0);
      cone['intensity'] = clampNum(cone['intensity'], 0.0, 10.0, 2.0);
      cone['background'] = clampNum(cone['background'], 0.0, 1.0, 0.3);
      cone['falloff'] = clampNum(cone['falloff'], 0.1, 5.0, 1.0);
      params['cone'] = cone;
    } else if (mode == 'area_spotlighting') {
      final area = Map<String, dynamic>.from(params['area'] ?? {});
      area['spread'] = clampNum(area['spread'], 0.1, 1.0, 0.4);
      area['depth'] = clampNum(area['depth'], 0.05, 0.6, 0.2);
      area['blur'] = clampNum(area['blur'], 0.1, 1.5, 0.6);
      area['intensity'] = clampNum(area['intensity'], 0.5, 5.0, 1.5);
      area['background'] = clampNum(area['background'], 0.0, 1.0, 0.3);
      area['falloff'] = clampNum(area['falloff'], 0.3, 3.0, 1.0);
      params['area'] = area;
    } else if (mode == 'zone_lighting') {
      final zone = Map<String, dynamic>.from(params['zone'] ?? {});
      zone['width'] = clampNum(zone['width'], 0.05, 0.8, 0.3);
      zone['angle'] = clampNum(zone['angle'], 0.0, 360.0, 0.0);
      params['zone'] = zone;
      // Zone adjustments
      final adjustments = Map<String, dynamic>.from(params['zoneAdjustments'] ?? {});
      adjustments['brightness'] = clampNum(adjustments['brightness'], -1.0, 1.0, 0.0);
      adjustments['contrast'] = clampNum(adjustments['contrast'], -1.0, 1.0, 0.0);
      adjustments['tint'] = clampNum(adjustments['tint'], -1.0, 1.0, 0.0);
      adjustments['warmth'] = clampNum(adjustments['warmth'], -1.0, 1.0, 0.0);
      params['zoneAdjustments'] = adjustments;
      // Zone selection
      final zoneId = params['zoneId'] as String?;
      if (zoneId != null && ['center', 'far', 'near'].contains(zoneId)) {
        params['zoneId'] = zoneId;
      }
    }

    return params;
  }

  static Map<String, dynamic> _tunnelLightingParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    params['mode'] = 'tunnel_lighting';

    double clampNum(dynamic v, double min, double max, double def) {
      final d = (v is num) ? v.toDouble() : def;
      if (d.isNaN) return def;
      return d.clamp(min, max);
    }

    final tunnel = Map<String, dynamic>.from(params['tunnel'] ?? {});
    tunnel['depth'] = clampNum(tunnel['depth'], 0.0, 1.0, 0.5);
    tunnel['intensity'] = clampNum(tunnel['intensity'], 0.0, 2.0, 1.0);
    tunnel['width'] = clampNum(tunnel['width'], 0.05, 0.5, 0.2);
    tunnel['softness'] = clampNum(tunnel['softness'], 1.0, 20.0, 8.0);
    tunnel['ambient'] = clampNum(tunnel['ambient'], 0.0, 1.0, 0.3);
    params['tunnel'] = tunnel;

    return params;
  }

  static Map<String, dynamic> _zoneLightingParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    params['mode'] = 'zone_lighting';

    double clampNum(dynamic v, double min, double max, double def) {
      final d = (v is num) ? v.toDouble() : def;
      if (d.isNaN) return def;
      return d.clamp(min, max);
    }

    final zone = Map<String, dynamic>.from(params['zone'] ?? {});
    zone['width'] = clampNum(zone['width'], 0.05, 0.8, 0.3);
    zone['angle'] = clampNum(zone['angle'], 0.0, 360.0, 0.0);
    params['zone'] = zone;

    // Zone adjustments
    final adjustments = Map<String, dynamic>.from(params['zoneAdjustments'] ?? {});
    adjustments['brightness'] = clampNum(adjustments['brightness'], -1.0, 1.0, 0.0);
    adjustments['contrast'] = clampNum(adjustments['contrast'], -1.0, 1.0, 0.0);
    adjustments['tint'] = clampNum(adjustments['tint'], -1.0, 1.0, 0.0);
    adjustments['warmth'] = clampNum(adjustments['warmth'], -1.0, 1.0, 0.0);
    params['zoneAdjustments'] = adjustments;

    // Zone selection
    final zoneId = params['zoneId'] as String?;
    if (zoneId != null && ['center', 'far', 'near'].contains(zoneId)) {
      params['zoneId'] = zoneId;
    }

    return params;
  }

  static Map<String, dynamic> _coneSpotlightParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    params['mode'] = 'cone_spotlight';

    double clampNum(dynamic v, double min, double max, double def) {
      final d = (v is num) ? v.toDouble() : def;
      if (d.isNaN) return def;
      return d.clamp(min, max);
    }

    final cone = Map<String, dynamic>.from(params['cone'] ?? {});
    cone['coneAngle'] = clampNum(cone['coneAngle'], 10.0, 100.0, 45.0);
    cone['lightX'] = clampNum(cone['lightX'], -100.0, 200.0, 0.0);
    cone['lightY'] = clampNum(cone['lightY'], -100.0, 200.0, 0.0);
    cone['lightZ'] = clampNum(cone['lightZ'], -100.0, 200.0, 50.0);
    cone['intensity'] = clampNum(cone['intensity'], 0.0, 10.0, 2.0);
    cone['background'] = clampNum(cone['background'], 0.0, 1.0, 0.3);
    cone['falloff'] = clampNum(cone['falloff'], 0.1, 5.0, 1.0);
    params['cone'] = cone;

    return params;
  }

  static Map<String, dynamic> _areaSpotlightingParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    params['mode'] = 'area_spotlighting';

    double clampNum(dynamic v, double min, double max, double def) {
      final d = (v is num) ? v.toDouble() : def;
      if (d.isNaN) return def;
      return d.clamp(min, max);
    }

    final area = Map<String, dynamic>.from(params['area'] ?? {});
    area['spread'] = clampNum(area['spread'], 0.1, 1.0, 0.4);
    area['depth'] = clampNum(area['depth'], 0.05, 0.6, 0.2);
    area['blur'] = clampNum(area['blur'], 0.1, 1.5, 0.6);
    area['intensity'] = clampNum(area['intensity'], 0.5, 5.0, 1.5);
    area['background'] = clampNum(area['background'], 0.0, 1.0, 0.3);
    area['falloff'] = clampNum(area['falloff'], 0.3, 3.0, 1.0);
    params['area'] = area;

    return params;
  }

  static Map<String, dynamic> _removeParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    String mode = (params['mode'] as String?) ?? 'mask';
    if (!['draw', 'mask'].contains(mode)) {
      mode = 'mask';
    }
    params['mode'] = mode;
    return params;
  }

  static Map<String, dynamic> _moveParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    final depthAware = params['depthAware'];
    if (depthAware is bool) {
      params['depthAware'] = depthAware;
    } else {
      params['depthAware'] = true; // Default to true
    }
    return params;
  }

  static Map<String, dynamic> _recolorParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    String mode = (params['mode'] as String?) ?? 'recolor';
    if (mode != 'recolor') {
      mode = 'recolor';
    }
    params['mode'] = mode;

    final masking = params['masking'] as String?;
    if (masking != null && ['none', 'masked_area'].contains(masking)) {
      params['masking'] = masking;
      params['maskingEnabled'] = masking == 'masked_area';
    } else {
      params['masking'] = 'none';
      params['maskingEnabled'] = false;
    }

    return params;
  }

  static Map<String, dynamic> _sceneTransferParamValidator(
    Map<String, dynamic> params,
  ) {
    params = Map<String, dynamic>.from(params);
    String mode = (params['mode'] as String?) ?? 'scene_text';
    if (!['scene_text', 'scene_reference'].contains(mode)) {
      mode = 'scene_text';
    }
    params['mode'] = mode;

    final masking = params['masking'] as String?;
    if (masking != null && ['none', 'object', 'background'].contains(masking)) {
      params['masking'] = masking;
      params['maskingEnabled'] = masking != 'none';
      if (masking == 'object' || masking == 'background') {
        params['applyMode'] = masking;
      }
    } else {
      params['masking'] = 'none';
      params['maskingEnabled'] = false;
    }

    // Handle prompt for scene_text mode
    if (mode == 'scene_text') {
      final prompt = params['prompt'] as String?;
      if (prompt != null && prompt.isNotEmpty) {
        params['prompt'] = prompt;
      }
    }

    // Handle reference image path for scene_reference mode
    if (mode == 'scene_reference') {
      final referenceImage = params['referenceImage'] as String?;
      if (referenceImage != null) {
        params['referenceImage'] = referenceImage;
      }
    }

    return params;
  }

  // ============================================================================
  // Catalog Entries
  // ============================================================================

  static Map<String, dynamic> _relightCatalogEntry() {
    return {
      'id': 'relight',
      'displayName': 'Relight',
      'description': 'General relighting tool. Adjusts scene lighting, spotlights, and mood using depth-aware lighting. Use specific lighting tools (tunnel_lighting, zone_lighting, cone_spotlight, area_spotlighting) for targeted lighting effects.',
      'modes': [
        {
          'id': 'tunnel_lighting',
          'label': 'Tunnel Lighting',
          'parameters': {
            'depth': {'min': 0.0, 'max': 1.0, 'default': 0.5},
            'intensity': {'min': 0.0, 'max': 2.0, 'default': 1.0},
            'width': {'min': 0.05, 'max': 0.5, 'default': 0.2},
            'softness': {'min': 1.0, 'max': 20.0, 'default': 8.0},
            'ambient': {'min': 0.0, 'max': 1.0, 'default': 0.3},
          },
        },
        {
          'id': 'cone_spotlight',
          'label': 'Cone Spotlight',
          'parameters': {
            'coneAngle': {'min': 10.0, 'max': 100.0, 'default': 45.0},
            'lightX': {'min': -100.0, 'max': 200.0, 'default': 0.0},
            'lightY': {'min': -100.0, 'max': 200.0, 'default': 0.0},
            'lightZ': {'min': -100.0, 'max': 200.0, 'default': 50.0},
            'intensity': {'min': 0.0, 'max': 10.0, 'default': 2.0},
            'background': {'min': 0.0, 'max': 1.0, 'default': 0.3},
            'falloff': {'min': 0.1, 'max': 5.0, 'default': 1.0},
          },
        },
        {
          'id': 'area_spotlighting',
          'label': 'Area Spotlighting',
          'parameters': {
            'spread': {'min': 0.1, 'max': 1.0, 'default': 0.4},
            'depth': {'min': 0.05, 'max': 0.6, 'default': 0.2},
            'blur': {'min': 0.1, 'max': 1.5, 'default': 0.6},
            'intensity': {'min': 0.5, 'max': 5.0, 'default': 1.5},
            'background': {'min': 0.0, 'max': 1.0, 'default': 0.3},
            'falloff': {'min': 0.3, 'max': 3.0, 'default': 1.0},
          },
        },
        {
          'id': 'zone_lighting',
          'label': 'Zone Lighting',
          'parameters': {
            'width': {'min': 0.05, 'max': 0.8, 'default': 0.3},
            'angle': {'min': 0.0, 'max': 360.0, 'default': 0.0},
          },
          'zones': ['center', 'far', 'near'],
          'zoneAdjustments': {
            'brightness': {'min': -1.0, 'max': 1.0, 'default': 0.0},
            'contrast': {'min': -1.0, 'max': 1.0, 'default': 0.0},
            'tint': {'min': -1.0, 'max': 1.0, 'default': 0.0},
            'warmth': {'min': -1.0, 'max': 1.0, 'default': 0.0},
          },
        },
      ],
    };
  }

  static Map<String, dynamic> _tunnelLightingCatalogEntry() {
    return {
      'id': 'tunnel_lighting',
      'displayName': 'Tunnel Lighting',
      'description': 'Creates a tunnel-like lighting effect that illuminates a specific depth range in the scene. Adjusts depth, intensity, width, softness, and ambient lighting.',
      'parameters': {
        'tunnel': {
          'depth': {'min': 0.0, 'max': 1.0, 'default': 0.5},
          'intensity': {'min': 0.0, 'max': 2.0, 'default': 1.0},
          'width': {'min': 0.05, 'max': 0.5, 'default': 0.2},
          'softness': {'min': 1.0, 'max': 20.0, 'default': 8.0},
          'ambient': {'min': 0.0, 'max': 1.0, 'default': 0.3},
        },
      },
    };
  }

  static Map<String, dynamic> _zoneLightingCatalogEntry() {
    return {
      'id': 'zone_lighting',
      'displayName': 'Zone Lighting',
      'description': 'Adjusts lighting in specific depth zones (center, far, near) with independent brightness, contrast, tint, and warmth controls for each zone.',
      'parameters': {
        'zone': {
          'width': {'min': 0.05, 'max': 0.8, 'default': 0.3},
          'angle': {'min': 0.0, 'max': 360.0, 'default': 0.0},
        },
        'zones': ['center', 'far', 'near'],
        'zoneAdjustments': {
          'brightness': {'min': -1.0, 'max': 1.0, 'default': 0.0},
          'contrast': {'min': -1.0, 'max': 1.0, 'default': 0.0},
          'tint': {'min': -1.0, 'max': 1.0, 'default': 0.0},
          'warmth': {'min': -1.0, 'max': 1.0, 'default': 0.0},
        },
      },
    };
  }

  static Map<String, dynamic> _coneSpotlightCatalogEntry() {
    return {
      'id': 'cone_spotlight',
      'displayName': 'Cone Spotlight',
      'description': 'Creates a 3D cone-based spotlight effect with adjustable light position, target position, cone angle, intensity, background, and falloff.',
      'parameters': {
        'cone': {
          'coneAngle': {'min': 10.0, 'max': 100.0, 'default': 45.0},
          'lightX': {'min': -100.0, 'max': 200.0, 'default': 0.0},
          'lightY': {'min': -100.0, 'max': 200.0, 'default': 0.0},
          'lightZ': {'min': -100.0, 'max': 200.0, 'default': 50.0},
          'intensity': {'min': 0.0, 'max': 10.0, 'default': 2.0},
          'background': {'min': 0.0, 'max': 1.0, 'default': 0.3},
          'falloff': {'min': 0.1, 'max': 5.0, 'default': 1.0},
        },
      },
    };
  }

  static Map<String, dynamic> _areaSpotlightingCatalogEntry() {
    return {
      'id': 'area_spotlighting',
      'displayName': 'Area Spotlighting',
      'description': 'Creates a 2D Gaussian-based area spotlight effect with adjustable spread, depth, blur, intensity, background, and falloff.',
      'parameters': {
        'area': {
          'spread': {'min': 0.1, 'max': 1.0, 'default': 0.4},
          'depth': {'min': 0.05, 'max': 0.6, 'default': 0.2},
          'blur': {'min': 0.1, 'max': 1.5, 'default': 0.6},
          'intensity': {'min': 0.5, 'max': 5.0, 'default': 1.5},
          'background': {'min': 0.0, 'max': 1.0, 'default': 0.3},
          'falloff': {'min': 0.3, 'max': 3.0, 'default': 1.0},
        },
      },
    };
  }

  static Map<String, dynamic> _removeCatalogEntry() {
    return {
      'id': 'remove',
      'displayName': 'Remove',
      'description': 'Removes unwanted objects or elements using Draw or Mask modes.',
      'modes': [
        {
          'id': 'draw',
          'label': 'Draw',
          'description': 'User draws directly over areas to remove.',
        },
        {
          'id': 'mask',
          'label': 'Mask',
          'description': 'Tap-to-select masking via SAM to select objects for removal.',
        },
      ],
    };
  }

  static Map<String, dynamic> _moveCatalogEntry() {
    return {
      'id': 'move',
      'displayName': 'Move',
      'description': 'Relocates selected objects while maintaining spatial context.',
      'parameters': {
        'depthAware': {
          'type': 'boolean',
          'default': true,
          'description': 'If true, movement uses depth-aware placement.',
        },
      },
    };
  }

  static Map<String, dynamic> _recolorCatalogEntry() {
    return {
      'id': 'recolor',
      'displayName': 'Recolor',
      'description': 'AI-powered colorization with optional masking.',
      'modes': [
        {
          'id': 'recolor',
          'label': 'Recolor',
          'maskingOptions': ['none', 'masked_area'],
        },
      ],
    };
  }

  static Map<String, dynamic> _sceneTransferCatalogEntry() {
    return {
      'id': 'scene_transfer',
      'displayName': 'Scene Transfer',
      'description': 'Transfers scene style or ambiance via text prompts or reference images, with optional masking.',
      'modes': [
        {
          'id': 'scene_text',
          'label': 'Scene via Text Prompt',
          'maskingOptions': ['none', 'object', 'background'],
        },
        {
          'id': 'scene_reference',
          'label': 'Scene via Reference Image',
          'maskingOptions': ['none', 'object', 'background'],
        },
      ],
    };
  }

  // ============================================================================
  // Screen Builders
  // ============================================================================

  static Widget _buildSpatialScreen(
    BuildContext context,
    AgentScreenConfig config,
    SpatialMode mode,
  ) {
    final imageState = ImageState();
    return SpatialScreen(
      selectedTab: NavTab.spatialEdit,
      imageState: imageState,
      isAgentMode: config.isAgentMode,
      agentStepParams: config.params,
      agentToolId: config.toolId,
      onAgentNext: config.onNext,
      onAgentSkip: config.onSkip,
      onAgentPrevious: config.onPrevious,
      onBack: config.onCancel ?? () => Navigator.of(context).maybePop(),
      onExitAgentMode: config.onExitAgentMode,
      onExitAgentModeWithReset: config.onExitAgentModeWithReset,
    );
  }

  static Widget _buildMagicTransferScreen(
    BuildContext context,
    AgentScreenConfig config,
  ) {
    final imageState = ImageState();
    return MagicTransferScreen(
      selectedTab: NavTab.magicTransfer,
      imageState: imageState,
      isAgentMode: config.isAgentMode,
      agentStepParams: config.params,
      agentToolId: config.toolId,
      onAgentNext: config.onNext,
      onAgentSkip: config.onSkip,
      onAgentPrevious: config.onPrevious,
      onBack: config.onCancel ?? () => Navigator.of(context).maybePop(),
      onExitAgentMode: config.onExitAgentMode,
      onExitAgentModeWithReset: config.onExitAgentModeWithReset,
    );
  }
}
