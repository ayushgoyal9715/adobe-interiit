// Liquid glass (glassmorphism) container widget
// Creates a frosted glass effect with blur, transparency, and subtle borders

import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class LiquidGlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? backgroundColor;
  final double blurSigma;
  final double opacity;
  final Color? borderColor;
  final double borderWidth;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius,
    this.backgroundColor,
    this.blurSigma = 10.0,
    this.opacity = 0.2,
    this.borderColor,
    this.borderWidth = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    final defaultBgColor = backgroundColor ??
        (colors?.text ?? Colors.white).withValues(alpha: opacity);
    final defaultBorderColor = borderColor ??
        (colors?.text ?? Colors.white).withValues(alpha: 0.3);

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          margin: margin,
          decoration: BoxDecoration(
            color: defaultBgColor,
            borderRadius: borderRadius ?? BorderRadius.circular(20),
            border: Border.all(
              color: defaultBorderColor,
              width: borderWidth,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

