// Ripple effect widget for visual feedback on image taps
// Displays an expanding circular ripple animation at the tap position
// Improved "Pro" approach with better fade-out and positioning

import 'package:flutter/material.dart';

class RippleEffect extends StatefulWidget {
  final Offset position;
  final Color color;
  final double maxRadius;
  final Duration duration;

  const RippleEffect({
    super.key,
    required this.position,
    this.color = Colors.white,
    this.maxRadius = 40.0,
    this.duration = const Duration(milliseconds: 600),
  });

  @override
  State<RippleEffect> createState() => _RippleEffectState();
}

class _RippleEffectState extends State<RippleEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _rippleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _rippleAnimation = Tween<double>(
      begin: 0.0,
      end: widget.maxRadius,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOut,
      ),
    );

    _controller.forward(from: 0.0);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // Animation completed, widget will be removed by parent
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _rippleAnimation,
      builder: (context, child) {
        // Container size expands from 0 to maxRadius * 2
        final containerSize = _rippleAnimation.value * 2;
        
        // Border opacity fades from 1.0 to 0.0
        final borderOpacity = 1.0 - _controller.value;
        // Fill opacity fades from 0.3 to 0.0
        final fillOpacity = 0.3 * (1.0 - _controller.value);

        return Positioned(
          left: widget.position.dx - _rippleAnimation.value, // Center the ripple
          top: widget.position.dy - _rippleAnimation.value,
          child: Container(
            width: containerSize,
            height: containerSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.color.withOpacity(borderOpacity),
                width: 2.0,
              ),
              color: widget.color.withOpacity(fillOpacity),
            ),
          ),
        );
      },
    );
  }
}

