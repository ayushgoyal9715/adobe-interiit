// Reusable image display widget with error handling
// Reduces duplication across the codebase

import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ImageDisplay extends StatelessWidget {
  final File? imageFile;
  final String? assetPath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Key? imageKey;
  final int? cacheWidth;
  final int? cacheHeight;
  final Widget? placeholder;
  final Widget? errorWidget;

  const ImageDisplay({
    super.key,
    this.imageFile,
    this.assetPath,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.imageKey,
    this.cacheWidth,
    this.cacheHeight,
    this.placeholder,
    this.errorWidget,
  }) : assert(
         imageFile != null || assetPath != null,
         'Either imageFile or assetPath must be provided',
       );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    final defaultErrorWidget =
        errorWidget ??
        Container(
          width: width ?? double.infinity,
          height: height ?? 300,
          color: colors.panel,
          child: Icon(Icons.image, size: 80, color: colors.muted),
        );

    if (imageFile != null) {
      return Image.file(
        imageFile!,
        key: imageKey,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
        errorBuilder: (context, error, stackTrace) => defaultErrorWidget,
      );
    } else if (assetPath != null) {
      return Image.asset(
        assetPath!,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) => defaultErrorWidget,
      );
    }

    return placeholder ?? defaultErrorWidget;
  }
}
