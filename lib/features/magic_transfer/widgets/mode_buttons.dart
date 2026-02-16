// Mode buttons widget (Scene, Recolor) for Magic Transfer

import 'package:flutter/material.dart';

class ModeButtons extends StatelessWidget {
  final String selectedMode;
  final Function(String) onModeChanged;

  const ModeButtons({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: _buildModeButton(context, 'Scene', Icons.dashboard_outlined),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: _buildModeButton(context, 'Recolor', Icons.palette_outlined),
          ),
        ],
      ),
    );
  }

  Widget _buildModeButton(BuildContext context, String label, IconData icon) {
    final isSelected = selectedMode == label;

    return GestureDetector(
      onTap: () => onModeChanged(label),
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
                            color: const Color.fromARGB(
                              107,
                              255,
                              255,
                              255,
                            ).withOpacity(0.2),
                            blurRadius: 10,
                            spreadRadius: 0,
                          ),
                          BoxShadow(
                            color: const Color.fromARGB(
                              125,
                              255,
                              255,
                              255,
                            ).withOpacity(0.2),
                            blurRadius: 10,
                            spreadRadius: 0,
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: const Color.fromARGB(
                              141,
                              255,
                              255,
                              255,
                            ).withOpacity(0.2),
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
            ],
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
  }
}
