import 'package:flutter/material.dart';

/// A widget that creates expanding circular ripple effects around a child widget.
/// Useful for creating visual feedback when buttons are pressed.
class RippleEffect extends StatefulWidget {
  final Widget child;
  final Color rippleColor;
  final double maxRadius;
  final int rippleCount;
  final Duration duration;
  final bool isAnimating;

  const RippleEffect({
    super.key,
    required this.child,
    this.rippleColor = Colors.white,
    this.maxRadius = 100.0,
    this.rippleCount = 3,
    this.duration = const Duration(milliseconds: 1500),
    this.isAnimating = false,
  });

  @override
  State<RippleEffect> createState() => _RippleEffectState();
}

class _RippleEffectState extends State<RippleEffect>
    with TickerProviderStateMixin {
  late List<AnimationController> _controllers;
  late List<Animation<double>> _animations;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.rippleCount,
      (index) => AnimationController(
        vsync: this,
        duration: widget.duration,
      ),
    );
    _animations = _controllers.map((controller) {
      return Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: controller,
          curve: Curves.easeOut,
        ),
      );
    }).toList();

    if (widget.isAnimating) {
      _startAnimations();
    }
  }

  @override
  void didUpdateWidget(RippleEffect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isAnimating && !oldWidget.isAnimating) {
      _startAnimations();
    } else if (!widget.isAnimating && oldWidget.isAnimating) {
      _stopAnimations();
    }
  }

  void _startAnimations() {
    for (int i = 0; i < _controllers.length; i++) {
      final delay = (widget.duration.inMilliseconds / widget.rippleCount) * i;
      Future.delayed(Duration(milliseconds: delay.toInt()), () {
        if (mounted) {
          _controllers[i].repeat();
        }
      });
    }
  }

  void _stopAnimations() {
    for (final controller in _controllers) {
      controller.stop();
      controller.reset();
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (widget.isAnimating) _buildRippleOverlay(),
        widget.child,
      ],
    );
  }

  Widget _buildRippleOverlay() {
    final diameter = widget.maxRadius * 2;

    return IgnorePointer(
      child: OverflowBox(
        alignment: Alignment.center,
        minWidth: 0,
        minHeight: 0,
        maxWidth: diameter,
        maxHeight: diameter,
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: List.generate(widget.rippleCount, (index) {
              return AnimatedBuilder(
                animation: _animations[index],
                builder: (context, child) {
                  final scale = _animations[index].value;
                  final opacity = 1.0 - scale;
                  return Container(
                    width: diameter * scale,
                    height: diameter * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.rippleColor.withOpacity(opacity * 0.6),
                        width: 2.0,
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ),
      ),
    );
  }
}

