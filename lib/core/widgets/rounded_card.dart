// Assumptions:
// - Rounded card widget with customizable border radius (default 12)
// - Supports tap callback and child widget
// - Uses Material for ripple effect on tap

import 'package:flutter/material.dart';

class RoundedCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double borderRadius;
  final Color? color;
  final EdgeInsets? padding;
  final double? width;
  final double? height;

  const RoundedCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = 12,
    this.color,
    this.padding,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor = color ?? theme.colorScheme.surface;

    Widget card = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      padding: padding,
      child: child,
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: card,
        ),
      );
    }

    return card;
  }
}

