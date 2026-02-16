// Reusable Lottie loading animation widget
// Replaces CircularProgressIndicator with a consistent lottie animation

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

class LottieLoadingWidget extends StatelessWidget {
  final double? width;
  final double? height;
  final Color? colorFilter;

  const LottieLoadingWidget({
    super.key,
    this.width,
    this.height,
    this.colorFilter,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Lottie.asset(
        'assets/lottie/Loading Lottie animation.json',
        width: width,
        height: height,
        fit: BoxFit.contain,
        repeat: true,
        animate: true,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

