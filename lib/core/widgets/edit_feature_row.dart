// Assumptions:
// - Row of circular feature buttons (Move, Remove, Relight, Recolor)
// - Each button has an icon and label
// - Selected button is highlighted with accent color
// - Button size: 60x60 dp
// - Supports tap callback with feature name

import 'package:flutter/material.dart';

enum EditFeature {
  lighting,
  move,
  remove,
}

class EditFeatureRow extends StatelessWidget {
  final EditFeature? selectedFeature;
  final Function(EditFeature)? onFeatureTap;

  const EditFeatureRow({
    super.key,
    this.selectedFeature,
    this.onFeatureTap,
  });

  @override
  Widget build(BuildContext context) {
    final features = [
      (EditFeature.lighting, Icons.lightbulb_outline, 'Lighting'),
      (EditFeature.move, Icons.open_with, 'Move'),
      (EditFeature.remove, Icons.delete_outline, 'Remove'),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: features.map((feature) {
          final (featureType, icon, label) = feature;
          final isSelected = selectedFeature == featureType;

          return GestureDetector(
            onTap: () => onFeatureTap?.call(featureType),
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
                          Icon(
                            icon,
                            size: 24,
                            color: Colors.grey[500], // Light grey
                          ),
                        ],
                      ),
                    ),
                  ]
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey[500], // Light grey
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

