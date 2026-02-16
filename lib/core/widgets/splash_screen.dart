import 'dart:async';
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onInitializationComplete;

  const SplashScreen({super.key, required this.onInitializationComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  double _logoOpacity = 0.0;
  double _screenOpacity = 1.0;
  bool _shouldShowLogo = false;

  @override
  void initState() {
    super.initState();
    _startAnimation();
  }

  void _startAnimation() {
    // Show logo widget immediately but with opacity 0
    setState(() {
      _shouldShowLogo = true;
    });

    // After 0.7 seconds, start fading in logo1.png
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _logoOpacity = 1.0;
        });
      }
    });

    // Wait for logo animation to complete, then fade out splash screen
    // 0.7s delay + 0.5s fade duration = 1.2s
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() {
          _screenOpacity = 0.0;
        });
        // Call callback after fade-out starts
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            widget.onInitializationComplete();
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _screenOpacity,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Spatia.png as background
            Image.asset('assets/logo and bg/Spatia.png', fit: BoxFit.cover),
            // logo1.png as overlay with fade-in animation
            if (_shouldShowLogo)
              AnimatedOpacity(
                opacity: _logoOpacity,
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeIn,
                child: Image.asset(
                  'assets/logo and bg/logo1.png',
                  fit: BoxFit.cover,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
