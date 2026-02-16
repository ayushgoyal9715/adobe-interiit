import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

enum LiquidGlassVariant {
  /// The main background navigation bar (Dark, blurry)
  navigationBar,

  /// The active selected item (Glowing, tinted)
  activePill,

  /// Standard inactive item (Transparent, subtle)
  standard,
}

/// Reusable liquid glass widget tuned for "Spatial" dark UI styles.
class LiquidGlassWidget extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  
  /// Determines the visual style of the glass (Bar vs Button)
  final LiquidGlassVariant variant;

  /// Overrides for specific tweaks
  final LiquidGlassSettings? customSettings;
  final double? customBorderRadius;
  final Color? glowColor;
  
  /// Whether to use grouped mode (for use inside LiquidGlassBlendGroup)
  final bool grouped;

  const LiquidGlassWidget({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.standard,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.onTap,
    this.onLongPress,
    this.customSettings,
    this.customBorderRadius,
    this.glowColor,
    this.grouped = false,
  });

  // --- Style Presets ---

  // 1. The Main Bar: Dark, high blur, subtle rim light
  static const LiquidGlassSettings _navBarSettings = LiquidGlassSettings(
    thickness: 20,
    blur: 30, // High blur for the background
    glassColor: Color(0x99050505), // Deep dark semi-transparent black
    lightIntensity: 0.4, // Subtle rim lighting
    saturation: 1.0,
    refractiveIndex: 1.1, 
  );

  // 2. The Active Pill: Lighter, glows with color (Purple in your image)
  static LiquidGlassSettings _activePillSettings(Color tint) => LiquidGlassSettings(
    thickness: 10,
    blur: 10,
    glassColor: tint.withOpacity(0.35), // The glow color
    lightIntensity: 0.8, // Brighter rim light to show selection
    saturation: 1.5, // Boost saturation of the background
    refractiveIndex: 1.05,
  );

  // 3. Standard: Subtle decoration
  static const LiquidGlassSettings _standardSettings = LiquidGlassSettings(
    thickness: 10,
    blur: 5,
    glassColor: Color(0x11FFFFFF),
    lightIntensity: 0.2,
    saturation: 1.0,
  );

  @override
  Widget build(BuildContext context) {
    // Determine Settings based on variant
    LiquidGlassSettings useSettings = customSettings ?? _getVariantSettings();
    
    // Determine Shape (Default to fully rounded capsule/stadium)
    // If no specific radius is given, we use a high number to ensure pill shape.
    final double radius = customBorderRadius ?? 100.0;
    final glassShape = LiquidRoundedSuperellipse(borderRadius: radius);

    // For grouped widgets, use LiquidGlass.grouped (no layer wrapper needed)
    // For standalone widgets, wrap in LiquidGlassLayer
    Widget glassContent;
    if (grouped) {
      glassContent = LiquidGlass.grouped(
        shape: glassShape,
        glassContainsChild: true,
        child: _buildContent(),
      );
    } else {
      glassContent = LiquidGlassLayer(
        settings: useSettings,
        child: LiquidGlass(
          shape: glassShape,
          glassContainsChild: true, // "Spatial" UI usually contains the content
          child: _buildContent(),
        ),
      );
    }

    // If it's an active pill, we add a subtle colored shadow behind it 
    // to simulate the "ambient glow" seen in your image.
    if (variant == LiquidGlassVariant.activePill) {
      glassContent = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: (glowColor ?? Colors.purpleAccent).withOpacity(0.3),
              blurRadius: 20,
              spreadRadius: -5,
            ),
          ],
        ),
        child: glassContent,
      );
    }

    if (onTap != null || onLongPress != null) {
      return GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        behavior: HitTestBehavior.translucent,
        child: glassContent,
      );
    }

    return glassContent;
  }

  LiquidGlassSettings _getVariantSettings() {
    switch (variant) {
      case LiquidGlassVariant.navigationBar:
        return _navBarSettings;
      case LiquidGlassVariant.activePill:
        // Default to the purple seen in the image if no color provided
        return _activePillSettings(glowColor ?? const Color(0xFF6B4DFF));
      case LiquidGlassVariant.standard:
        return _standardSettings;
    }
  }

  Widget _buildContent() {
    Widget content = child;

    if (padding != null) content = Padding(padding: padding!, child: content);
    
    if (width != null || height != null) {
      content = SizedBox(width: width, height: height, child: content);
    }

    if (margin != null) content = Container(margin: margin, child: content);

    return content;
  }
}

/// Reusable liquid glass layer wrapper
/// Wraps content with a glass layer effect
class LiquidGlassLayerWidget extends StatelessWidget {
  final Widget child;
  final LiquidGlassSettings? settings;

  const LiquidGlassLayerWidget({
    super.key,
    required this.child,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassLayer(
      settings: settings ??
          const LiquidGlassSettings(
            thickness: 16,
            blur: 12,
            glassColor: Color(0x33FFFFFF),
            lightIntensity: 1.3,
            saturation: 1.2,
          ),
      child: child,
    );
  }
}

/// Reusable liquid glass blend group
/// Groups multiple glass widgets to share the same glass layer
class LiquidGlassBlendGroupWidget extends StatelessWidget {
  final Widget child;
  final double blend;

  const LiquidGlassBlendGroupWidget({
    super.key,
    required this.child,
    this.blend = 28.0,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassBlendGroup(
      blend: blend,
      child: child,
    );
  }
}