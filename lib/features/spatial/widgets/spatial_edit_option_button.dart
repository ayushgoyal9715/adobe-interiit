// Assumptions:
// - Circular button with icon and label
// - Icon can be custom widget or IconData
// - Label text below icon
// - Optional selection state
// - Uses app theme colors

import 'dart:math' as math;
import 'package:flutter/material.dart';

class SpatialEditOptionButton extends StatelessWidget {
  final String label;
  final Widget? icon;
  final IconData? iconData;
  final bool isSelected;
  final VoidCallback? onTap;

  const SpatialEditOptionButton({
    super.key,
    required this.label,
    this.icon,
    this.iconData,
    this.isSelected = false,
    this.onTap,
  }) : assert(icon != null || iconData != null, 'Either icon or iconData must be provided');

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Button with purple background and glow
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.2,
                    colors: [
                      const Color.fromARGB(125, 75, 28, 119), // Lighter purple
                      const Color.fromARGB(172, 104, 18, 104), // Darker purple
                      const Color.fromARGB(255, 10, 2, 10), // Darkest purple
                    ],
                    stops: const [0.0, 0.6, 1.0],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: const Color.fromARGB(184, 255, 255, 255)
                                .withOpacity(1),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: const Color.fromARGB(162, 245, 245, 245)
                                .withOpacity(0.4),
                            blurRadius: 30,
                            spreadRadius: 4,
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: const Color.fromARGB(163, 255, 255, 255)
                                .withOpacity(0.2),
                            blurRadius: 10,
                            spreadRadius: 0,
                          ),
                        ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    icon ??
                        Icon(
                          iconData,
                          size: 24,
                          color: Colors.grey[500], // Light grey
                        ),
                  ],
                ),
              ),
              // Sparkle effect for selected button
              if (isSelected)
                ...List.generate(6, (index) {
                  final angle = (index * 60.0) * (math.pi / 180.0);
                  final distance = 35.0;
                  final x = distance * math.cos(angle);
                  final y = distance * math.sin(angle);
                  return Positioned(
                    left: 30 + x - 2,
                    top: 30 + y - 2,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.white.withOpacity(0.8),
                            blurRadius: 4,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[500], // Light grey
                decoration: TextDecoration.none,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

