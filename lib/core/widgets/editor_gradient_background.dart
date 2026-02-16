import 'package:flutter/material.dart';

/// Gradient background for editor screens
/// - Top: Black
/// - Mid (70%): Transition point
/// - Bottom: Purple (Color.fromARGB(156, 61, 11, 61))
class EditorGradientBackground extends StatelessWidget {
  final Widget child;

  const EditorGradientBackground({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.7, 1.0],
          colors: [
            Color(0xFF000000), // Black at top
            Color.fromARGB(255, 21, 10, 21), // Transition at 70%
            Color.fromARGB(255, 30, 2, 30), // Purple at bottom
          ],
        ),
      ),
      child: child,
    );
  }
}

