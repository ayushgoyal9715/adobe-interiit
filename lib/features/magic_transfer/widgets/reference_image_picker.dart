// Reference image picker widget for Scene mode

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/image_state.dart';
import '../../../core/widgets/image_display.dart';

class ReferenceImagePicker extends StatefulWidget {
  final File? referenceImage;
  final bool isProcessing;
  final ImageState imageState;
  final Function(File?) onImageChanged;

  const ReferenceImagePicker({
    super.key,
    this.referenceImage,
    required this.isProcessing,
    required this.imageState,
    required this.onImageChanged,
  });

  @override
  State<ReferenceImagePicker> createState() => _ReferenceImagePickerState();
}

class _ReferenceImagePickerState extends State<ReferenceImagePicker> {
  final ImagePicker _imagePicker = ImagePicker();

  Future<void> _pickReferenceImage() async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );

      if (pickedFile != null) {
        widget.onImageChanged(File(pickedFile.path));
      }
    } catch (e) {
      print('[ReferenceImagePicker] Error picking image: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.muted.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          if (widget.referenceImage != null) ...[
            // Show reference image preview
            Container(
              height: 150,
              margin: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: colors.muted.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ImageDisplay(
                  imageFile: widget.referenceImage!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            // Clear button
            Padding(
              padding: const EdgeInsets.only(
                left: 8,
                right: 8,
                bottom: 8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: widget.isProcessing
                        ? null
                        : () {
                            widget.onImageChanged(null);
                          },
                    icon: Icon(
                      Icons.clear,
                      size: 16,
                      color: const Color(0xFFC9C9D1), // Brighter for better visibility
                    ),
                    label: Text(
                      'Clear',
                      style: TextStyle(
                        color: const Color(0xFFC9C9D1), // Brighter for better visibility
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            // Image picker button
            Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.isProcessing ||
                          widget.imageState.selectedImage == null
                      ? null
                      : _pickReferenceImage,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate,
                          color: colors.accent,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Select Reference Image',
                          style: TextStyle(
                            color: colors.accent,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

