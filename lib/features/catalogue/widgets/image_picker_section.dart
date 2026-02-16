import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class CatalogueImagePickerSection extends StatelessWidget {
  final File? modelImage;
  final File? garmentImage;
  final VoidCallback? onPickModel;  // Made nullable
  final VoidCallback onPickGarment;
  final bool showModelPicker;  // New parameter

  const CatalogueImagePickerSection({
    super.key,
    this.modelImage,
    this.garmentImage,
    this.onPickModel,  // Now nullable
    required this.onPickGarment,
    this.showModelPicker = true,  // Default to true for backward compatibility
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Only show model picker if showModelPicker is true
          if (showModelPicker)
            Expanded(
              child: _buildImagePicker(
                context,
                label: 'Model Image',
                image: modelImage,
                onTap: onPickModel ?? () {},  // Provide empty callback if null
                icon: Icons.person_outline,
              ),
            ),
          if (showModelPicker) const SizedBox(width: 12),
          // Garment picker always shown
          Expanded(
            child: _buildImagePicker(
              context,
              label: 'Garment Image',
              image: garmentImage,
              onTap: onPickGarment,
              icon: Icons.checkroom_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePicker(
    BuildContext context, {
    required String label,
    required File? image,
    required VoidCallback onTap,
    required IconData icon,
  }) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: colors.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colors.muted.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: image != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildPlaceholder(context, label, icon, colors);
                  },
                ),
              )
            : _buildPlaceholder(context, label, icon, colors),
      ),
    );
  }

  Widget _buildPlaceholder(
    BuildContext context,
    String label,
    IconData icon,
    AppColors colors,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: colors.muted, size: 32),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: colors.muted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

