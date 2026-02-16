// Assumptions:
// - Dark theme is default to match screenshots
// - Light theme is available but not used by default
// - Colors use exact hex values as specified
// - Material3 is used where appropriate
// - Custom colors accessible via Theme.of(context).extension<AppColors>()

import 'package:flutter/material.dart';

// Custom color extension for app-specific colors
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  final Color panel;
  final Color muted;
  final Color accent;
  final Color text;
  final Color whiteBackground;

  const AppColors({
    required this.background,
    required this.panel,
    required this.muted,
    required this.accent,
    required this.text,
    required this.whiteBackground,
  });

  @override
  AppColors copyWith({
    Color? background,
    Color? panel,
    Color? muted,
    Color? accent,
    Color? text,
    Color? whiteBackground,
  }) {
    return AppColors(
      background: background ?? this.background,
      panel: panel ?? this.panel,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      text: text ?? this.text,
      whiteBackground: whiteBackground ?? this.whiteBackground,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      text: Color.lerp(text, other.text, t)!,
      whiteBackground: Color.lerp(whiteBackground, other.whiteBackground, t)!,
    );
  }
}

class AppTheme {
  // Primary Background - Deep near-black / charcoal gray
  static const Color background = Color(0xFF0A0A0D);
  static const Color backgroundAlt = Color(0xFF0F0F12);
  
  // Cards & Panels - Dark matte gray
  static const Color panel = Color(0xFF1A1A1F);
  static const Color panelAlt = Color(0xFF1C1C22);
  
  // Text Colors
  static const Color text = Color(0xFFFFFFFF); // Primary text - White
  static const Color textSecondary = Color(0xFFC9C9D1); // Secondary text - Soft gray
  static const Color muted = Color.fromARGB(255, 45, 45, 49); // Tertiary/hint text - Muted gray
  
  // Primary Accent - Electric Purple / Neon Violet
  static const Color accent = Color(0xFF8F4BFF); // Mid tone purple (primary accent)
  
  // Purple Gradient Color Palette
  // Light tones
  static const Color purpleLight = Color(0xFFBC6AFF);
  static const Color purpleLightAlt = Color(0xFFD28BFF);
  
  // Mid tones
  static const Color purpleMid = Color(0xFF8F4BFF);
  static const Color purpleMidAlt = Color(0xFF7B38E6);
  
  // Dark tones
  static const Color purpleDark = Color(0xFF4A1BB4);
  static const Color purpleDarkAlt = Color(0xFF3A1197);
  
  // Secondary Accent Colors
  static const Color secondaryAccent = Color(0xFFA879F5);
  static const Color secondaryAccentAlt = Color(0xFFC08DFF);
  
  // Utility colors
  static const Color whiteBackground = Color(0xFFFFFFFF);
  
  // Legacy color constants for backward compatibility
  static const Color surface = Color(0xFF1A1A1F);
  static const Color card = Color(0xFF1C1C22);
  static const Color primary = Color(0xFF8F4BFF);
  static const Color divider = Color(0xFF2A2A35);
  
  // Purple Gradients
  static const Gradient purpleGradient = LinearGradient(
    colors: [
      Color(0xFFBC6AFF), // Light
      Color(0xFF8F4BFF), // Mid
      Color(0xFF7B38E6), // Mid-alt
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const Gradient purpleGradientLight = LinearGradient(
    colors: [
      Color(0xFFD28BFF), // Light-alt
      Color(0xFFBC6AFF), // Light
      Color(0xFFA879F5), // Secondary accent
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  static const Gradient purpleGradientDark = LinearGradient(
    colors: [
      Color(0xFF7B38E6), // Mid-alt
      Color(0xFF4A1BB4), // Dark
      Color(0xFF3A1197), // Dark-alt
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  // Updated floating action gradient with purple tones
  static const Gradient floatingActionGradient = LinearGradient(
    colors: [
      Color(0xFFD28BFF),
      Color(0xFFBC6AFF),
      Color(0xFF8F4BFF),
      Color(0xFF7B38E6),
      Color(0xFF4A1BB4),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  
  // Purple glow effects for cards and interactive elements
  static List<BoxShadow> get purpleGlow => [
    BoxShadow(
      color: const Color(0xFF8F4BFF).withValues(alpha: 0.3),
      blurRadius: 12,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: const Color(0xFF8F4BFF).withValues(alpha: 0.15),
      blurRadius: 24,
      spreadRadius: -4,
      offset: const Offset(0, 8),
    ),
  ];
  
  static List<BoxShadow> get purpleGlowSubtle => [
    BoxShadow(
      color: const Color(0xFF8F4BFF).withValues(alpha: 0.2),
      blurRadius: 8,
      spreadRadius: 0,
      offset: const Offset(0, 2),
    ),
  ];
  
  static List<BoxShadow> get purpleGlowStrong => [
    BoxShadow(
      color: const Color(0xFFBC6AFF).withValues(alpha: 0.4),
      blurRadius: 16,
      spreadRadius: 2,
      offset: const Offset(0, 4),
    ),
    BoxShadow(
      color: const Color(0xFF8F4BFF).withValues(alpha: 0.3),
      blurRadius: 32,
      spreadRadius: -4,
      offset: const Offset(0, 8),
    ),
  ];

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark(
        primary: accent,
        surface: panel,
        onSurface: text,
        onPrimary: Colors.white,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: text, // White
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: text, // White
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: textSecondary, // Soft gray #C9C9D1
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: text, // White
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          color: textSecondary, // Soft gray
        ),
      ),
      cardTheme: CardThemeData(
        color: panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        shadowColor: const Color(0xFF8F4BFF).withValues(alpha: 0.2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1A1A1F),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: const Color(0xFF8F4BFF).withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: const Color(0xFF8F4BFF).withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: Color(0xFF8F4BFF),
            width: 2,
          ),
        ),
        hintStyle: const TextStyle(
          color: Color(0xFF7A7A88),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: panel,
        contentTextStyle: const TextStyle(
          color: text,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 12,
        showCloseIcon: true,
        closeIconColor: textSecondary,
      ),
      extensions: <ThemeExtension<dynamic>>[
        const AppColors(
          background: background,
          panel: panel,
          muted: muted,
          accent: accent,
          text: text,
          whiteBackground: whiteBackground,
        ),
      ],
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: accent,
        surface: Colors.white,
        onSurface: Colors.black87,
        onPrimary: Colors.white,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Colors.black87,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: Colors.black54,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
      ),
      extensions: <ThemeExtension<dynamic>>[
        const AppColors(
          background: background,
          panel: panel,
          muted: muted,
          accent: accent,
          text: text,
          whiteBackground: whiteBackground,
        ),
      ],
    );
  }
}

