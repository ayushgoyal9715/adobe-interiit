// Background image for home screen
// Uses the home_screen_bg.png from assets/logo and bg folder

import 'package:flutter/material.dart';

class HomeBackgroundGradient extends StatelessWidget {
  const HomeBackgroundGradient({super.key});

  static const String _imagePath = 'assets/logo and bg/home_screen_bg.png';
  static const double _targetSaturation = 1;
  static const double _targetContrast = 1.0;
  static const double _brightnessDelta = 0.0;
  static const double _overlayOpacity = 0.1; // Reduced from 0.3 to make background more visible

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _applyColorAdjustments(Image.asset(_imagePath, fit: BoxFit.cover)),
          Container(color: Colors.black.withOpacity(_overlayOpacity)),
        ],
      ),
    );
  }

  Widget _applyColorAdjustments(Widget child) {
    Widget current = child;

    current = ColorFiltered(
      colorFilter: ColorFilter.matrix(_brightnessMatrix(_brightnessDelta)),
      child: current,
    );

    current = ColorFiltered(
      colorFilter: ColorFilter.matrix(_contrastMatrix(_targetContrast)),
      child: current,
    );

    current = ColorFiltered(
      colorFilter: ColorFilter.matrix(_saturationMatrix(_targetSaturation)),
      child: current,
    );

    return current;
  }

  List<double> _saturationMatrix(double saturation) {
    final double invSat = 1 - saturation;
    const double r = 0.2126;
    const double g = 0.7152;
    const double b = 0.0722;

    return <double>[
      invSat * r + saturation,
      invSat * g,
      invSat * b,
      0,
      0,
      invSat * r,
      invSat * g + saturation,
      invSat * b,
      0,
      0,
      invSat * r,
      invSat * g,
      invSat * b + saturation,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  List<double> _contrastMatrix(double contrast) {
    final double translate = 0.5 * (1 - contrast);

    return <double>[
      contrast,
      0,
      0,
      0,
      translate,
      0,
      contrast,
      0,
      0,
      translate,
      0,
      0,
      contrast,
      0,
      translate,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  List<double> _brightnessMatrix(double value) {
    return <double>[
      1,
      0,
      0,
      0,
      value,
      0,
      1,
      0,
      0,
      value,
      0,
      0,
      1,
      0,
      value,
      0,
      0,
      0,
      1,
      0,
    ];
  }
}
