// Assumptions:
// - Large white rectangular placeholder for image
// - Rounded corners
// - Can display image from file or asset
// - Uses white background color from theme

import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/image_display.dart';

class SpatialImagePreview extends StatelessWidget {
  final File? imageFile;
  final String? imageAsset;
  final double? width;
  final double? height;

  const SpatialImagePreview({
    super.key,
    this.imageFile,
    this.imageAsset,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Container(
      width: width,
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 16.0),
      decoration: BoxDecoration(
        color: colors.whiteBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _buildImageContent(context, colors),
      ),
    );
  }

  Widget _buildImageContent(BuildContext context, AppColors colors) {
    if (imageFile != null || imageAsset != null) {
      return ImageDisplay(
        imageFile: imageFile,
        assetPath: imageAsset,
        fit: BoxFit.cover,
        errorWidget: _buildPlaceholder(colors),
      );
    } else {
      return _buildPlaceholder(colors);
    }
  }

  Widget _buildPlaceholder(AppColors colors) {
    return Container(
      color: colors.whiteBackground,
      child: Center(
        child: Icon(
          Icons.image,
          size: 80,
          color: colors.muted,
        ),
      ),
    );
  }
}

