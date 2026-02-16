import 'dart:convert';

/// Model for storing all editing state in EXIF metadata (JPEG/TIFF only)
class EditState {
  final SpotlightState? spotlight; // Cone Spotlight (3D cone-based)
  final AreaSpotlightState? areaSpotlight; // Area Spotlighting (2D Gaussian-based)
  final TunnelLightingState? tunnelLighting;
  final ZoneLightingState? zoneLighting;
  final FocusState? focus;
  final DateTime? lastModified;
  final String? appVersion;

  EditState({
    this.spotlight,
    this.areaSpotlight,
    this.tunnelLighting,
    this.zoneLighting,
    this.focus,
    DateTime? lastModified,
    String? appVersion,
  })  : lastModified = lastModified ?? DateTime.now(),
        appVersion = appVersion ?? '1.0.0';

  // Serialize to JSON
  Map<String, dynamic> toJson() {
    return {
      'spotlight': spotlight?.toJson(),
      'areaSpotlight': areaSpotlight?.toJson(),
      'tunnelLighting': tunnelLighting?.toJson(),
      'zoneLighting': zoneLighting?.toJson(),
      'focus': focus?.toJson(),
      'lastModified': lastModified?.toIso8601String(),
      'appVersion': appVersion,
    };
  }

  // Deserialize from JSON
  factory EditState.fromJson(Map<String, dynamic> json) {
    return EditState(
      spotlight: json['spotlight'] != null
          ? SpotlightState.fromJson(json['spotlight'])
          : null,
      areaSpotlight: json['areaSpotlight'] != null
          ? AreaSpotlightState.fromJson(json['areaSpotlight'])
          : null,
      tunnelLighting: json['tunnelLighting'] != null
          ? TunnelLightingState.fromJson(json['tunnelLighting'])
          : null,
      zoneLighting: json['zoneLighting'] != null
          ? ZoneLightingState.fromJson(json['zoneLighting'])
          : null,
      focus: json['focus'] != null
          ? FocusState.fromJson(json['focus'])
          : null,
      lastModified: json['lastModified'] != null
          ? DateTime.parse(json['lastModified'])
          : null,
      appVersion: json['appVersion'] as String?,
    );
  }

  String toJsonString() => jsonEncode(toJson());
  factory EditState.fromJsonString(String jsonString) =>
      EditState.fromJson(jsonDecode(jsonString));
}

/// Area Spotlighting state (2D Gaussian-based)
class AreaSpotlightState {
  final double? xPosition;
  final double? yPosition;
  final double? depthPosition;
  final double spread;
  final double depthTolerance;
  final double edgeBlur;
  final double intensity;
  final double backgroundIntensity;
  final double falloff;

  AreaSpotlightState({
    this.xPosition,
    this.yPosition,
    this.depthPosition,
    required this.spread,
    required this.depthTolerance,
    required this.edgeBlur,
    required this.intensity,
    required this.backgroundIntensity,
    required this.falloff,
  });

  Map<String, dynamic> toJson() => {
        'xPosition': xPosition,
        'yPosition': yPosition,
        'depthPosition': depthPosition,
        'spread': spread,
        'depthTolerance': depthTolerance,
        'edgeBlur': edgeBlur,
        'intensity': intensity,
        'backgroundIntensity': backgroundIntensity,
        'falloff': falloff,
      };

  factory AreaSpotlightState.fromJson(Map<String, dynamic> json) {
    return AreaSpotlightState(
      xPosition: json['xPosition']?.toDouble(),
      yPosition: json['yPosition']?.toDouble(),
      depthPosition: json['depthPosition']?.toDouble(),
      spread: json['spread']?.toDouble() ?? 0.4,
      depthTolerance: json['depthTolerance']?.toDouble() ?? 0.25,
      edgeBlur: json['edgeBlur']?.toDouble() ?? 0.8,
      intensity: json['intensity']?.toDouble() ?? 2.0,
      backgroundIntensity: json['backgroundIntensity']?.toDouble() ?? 0.3,
      falloff: json['falloff']?.toDouble() ?? 1.5,
    );
  }
}

/// Cone Spotlight editing state (3D cone-based)
class SpotlightState {
  final double? targetX;
  final double? targetY;
  final double? targetZ;
  final double lightX;
  final double lightY;
  final double lightZ;
  final double coneAngle;
  final double intensity;
  final double backgroundIntensity;
  final double falloff;
  final String? tapMode;

  SpotlightState({
    this.targetX,
    this.targetY,
    this.targetZ,
    required this.lightX,
    required this.lightY,
    required this.lightZ,
    required this.coneAngle,
    required this.intensity,
    required this.backgroundIntensity,
    required this.falloff,
    this.tapMode,
  });

  Map<String, dynamic> toJson() => {
        'targetX': targetX,
        'targetY': targetY,
        'targetZ': targetZ,
        'lightX': lightX,
        'lightY': lightY,
        'lightZ': lightZ,
        'coneAngle': coneAngle,
        'intensity': intensity,
        'backgroundIntensity': backgroundIntensity,
        'falloff': falloff,
        'tapMode': tapMode,
      };

  factory SpotlightState.fromJson(Map<String, dynamic> json) {
    return SpotlightState(
      targetX: json['targetX']?.toDouble(),
      targetY: json['targetY']?.toDouble(),
      targetZ: json['targetZ']?.toDouble(),
      lightX: json['lightX']?.toDouble() ?? 0.5,
      lightY: json['lightY']?.toDouble() ?? 0.0,
      lightZ: json['lightZ']?.toDouble() ?? 1.0,
      coneAngle: json['coneAngle']?.toDouble() ?? 30.0,
      intensity: json['intensity']?.toDouble() ?? 1.5,
      backgroundIntensity: json['backgroundIntensity']?.toDouble() ?? 0.2,
      falloff: json['falloff']?.toDouble() ?? 1.0,
      tapMode: json['tapMode'] as String?,
    );
  }
}

/// Tunnel lighting state
class TunnelLightingState {
  final double targetDepth;
  final double intensity;
  final double beamWidth;
  final double beamSoftness;
  final double ambient;

  TunnelLightingState({
    required this.targetDepth,
    required this.intensity,
    required this.beamWidth,
    required this.beamSoftness,
    required this.ambient,
  });

  Map<String, dynamic> toJson() => {
        'targetDepth': targetDepth,
        'intensity': intensity,
        'beamWidth': beamWidth,
        'beamSoftness': beamSoftness,
        'ambient': ambient,
      };

  factory TunnelLightingState.fromJson(Map<String, dynamic> json) {
    return TunnelLightingState(
      targetDepth: json['targetDepth']?.toDouble() ?? 0.5,
      intensity: json['intensity']?.toDouble() ?? 1.0,
      beamWidth: json['beamWidth']?.toDouble() ?? 0.2,
      beamSoftness: json['beamSoftness']?.toDouble() ?? 5.0,
      ambient: json['ambient']?.toDouble() ?? 0.2,
    );
  }
}

/// Zone lighting state
class ZoneLightingState {
  final double center;
  final double bandwidth;
  final double? angle;
  final double? tapX;
  final double? tapY;
  final Map<String, Map<String, double>> adjustments;
  final String? mode;
  final String? selectedRegion;

  ZoneLightingState({
    required this.center,
    required this.bandwidth,
    this.angle,
    this.tapX,
    this.tapY,
    required this.adjustments,
    this.mode,
    this.selectedRegion,
  });

  Map<String, dynamic> toJson() => {
        'center': center,
        'bandwidth': bandwidth,
        'angle': angle,
        'tapX': tapX,
        'tapY': tapY,
        'adjustments': adjustments,
        'mode': mode,
        'selectedRegion': selectedRegion,
      };

  factory ZoneLightingState.fromJson(Map<String, dynamic> json) {
    return ZoneLightingState(
      center: json['center']?.toDouble() ?? 0.5,
      bandwidth: json['bandwidth']?.toDouble() ?? 0.3,
      angle: json['angle']?.toDouble(),
      tapX: json['tapX']?.toDouble(),
      tapY: json['tapY']?.toDouble(),
      adjustments: json['adjustments'] != null
          ? Map<String, Map<String, double>>.from(
              json['adjustments'].map(
                (key, value) => MapEntry(
                  key.toString(),
                  Map<String, double>.from(
                    (value as Map).map(
                      (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
                    ),
                  ),
                ),
              ),
            )
          : {
              'center': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
              'far': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
              'near': {'brightness': 0.0, 'contrast': 0.0, 'tint': 0.0, 'warmth': 0.0},
            },
      mode: json['mode'] as String?,
      selectedRegion: json['selectedRegion'] as String?,
    );
  }
}

/// Focus state
class FocusState {
  final String? feature;
  final double sliderValue;

  FocusState({
    this.feature,
    required this.sliderValue,
  });

  Map<String, dynamic> toJson() => {
        'feature': feature,
        'sliderValue': sliderValue,
      };

  factory FocusState.fromJson(Map<String, dynamic> json) {
    return FocusState(
      feature: json['feature'] as String?,
      sliderValue: json['sliderValue']?.toDouble() ?? 0.5,
    );
  }
}
