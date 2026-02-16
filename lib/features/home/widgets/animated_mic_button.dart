import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_theme.dart';
import 'ripple_effect.dart';

/// An animated mic button that can move from one position to another
/// and includes continuous ripple effects.
class AnimatedMicButton extends StatefulWidget {
  final Offset startPosition;
  final Offset endPosition;
  final Duration animationDuration;
  final VoidCallback? onTap;
  final bool showRipples;
  final bool isListening;
  final bool showUploadIcon;

  const AnimatedMicButton({
    super.key,
    required this.startPosition,
    required this.endPosition,
    this.animationDuration = const Duration(milliseconds: 1200),
    this.onTap,
    this.showRipples = true,
    this.isListening = false,
    this.showUploadIcon = false,
  });

  @override
  State<AnimatedMicButton> createState() => _AnimatedMicButtonState();
}

class _AnimatedMicButtonState extends State<AnimatedMicButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _positionController;
  late Animation<Offset> _positionAnimation;
  bool _isAnimationLocked = false; // Lock animation once completed
  Size? _cachedScreenSize;
  Offset? _finalPixelPosition;

  @override
  void initState() {
    super.initState();
    _positionController = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );

    _configurePositionAnimation();

    // Listen for animation completion and cache final position
    _positionController.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_isAnimationLocked) {
        final screenSize = _cachedScreenSize;
        if (screenSize != null) {
          setState(() {
            _finalPixelPosition = Offset(
              widget.endPosition.dx * screenSize.width,
              widget.endPosition.dy * screenSize.height,
            );
            _isAnimationLocked = true; // Lock the animation
          });
        }
      }
    });

    // Start animation once after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startPositionAnimation();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Cache screen size on first access
    if (_cachedScreenSize == null) {
      _cachedScreenSize = MediaQuery.of(context).size;
    }
  }

  @override
  void didUpdateWidget(AnimatedMicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isAnimationLocked || _finalPixelPosition != null) return;

    final didPositionsChange =
        oldWidget.startPosition != widget.startPosition ||
        oldWidget.endPosition != widget.endPosition;
    final didDurationChange =
        oldWidget.animationDuration != widget.animationDuration;

    if (didDurationChange) {
      _positionController.duration = widget.animationDuration;
    }

    if (didPositionsChange || didDurationChange) {
      _configurePositionAnimation();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startPositionAnimation(reset: true);
      });
    }
  }

  @override
  void dispose() {
    _positionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    final screenSize = _cachedScreenSize ?? MediaQuery.of(context).size;

    if (_isAnimationLocked && _finalPixelPosition != null) {
      return _buildMicAtPosition(_finalPixelPosition!, colors);
    }

    return AnimatedBuilder(
      animation: _positionAnimation,
      builder: (context, child) {
        final position = Offset(
          _positionAnimation.value.dx * screenSize.width,
          _positionAnimation.value.dy * screenSize.height,
        );
        return _buildMicAtPosition(position, colors);
      },
    );
  }

  Widget _buildMicAtPosition(Offset pixelPosition, AppColors colors) {
    final buttonWidget = GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.panel.withValues(alpha: 0.3),
          border: Border.all(
            color: colors.accent.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Center(
          child: Icon(
            widget.showUploadIcon
                ? CupertinoIcons.photo_on_rectangle
                : (widget.isListening ? CupertinoIcons.mic_fill : CupertinoIcons.mic),
            color: colors.accent,
            size: 28,
          ),
        ),
      ),
    );

    return Positioned(
      left: pixelPosition.dx - 30,
      top: pixelPosition.dy - 30,
      child: SizedBox(
        width: 60,
        height: 60,
        child: widget.showRipples
            ? RippleEffect(
                isAnimating: widget.showRipples,
                rippleColor: colors.accent,
                maxRadius: 80.0,
                rippleCount: 3,
                duration: const Duration(milliseconds: 1500),
                child: buttonWidget,
              )
            : buttonWidget,
      ),
    );
  }

  void _configurePositionAnimation() {
    _positionAnimation =
        Tween<Offset>(
          begin: widget.startPosition,
          end: widget.endPosition,
        ).animate(
          CurvedAnimation(
            parent: _positionController,
            curve: Curves.easeInOutCubic,
          ),
        );
  }

  void _startPositionAnimation({bool reset = false}) {
    if (!mounted || _isAnimationLocked) return;

    if (reset) {
      _positionController.reset();
    } else if (_positionController.isAnimating ||
        _positionController.isCompleted) {
      return;
    }

    _positionController.forward();
  }
}
