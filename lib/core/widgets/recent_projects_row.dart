// Assumptions:
// - Horizontal scrollable row of project thumbnails
// - Each thumbnail is a rounded square card
// - Uses placeholder images from assets or real file paths
// - Thumbnail size: 64x64 dp

import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/models/mock_models.dart';
import '../../core/models/saved_image.dart';
import 'rounded_card.dart';
import 'image_display.dart';

class RecentProjectsRow extends StatelessWidget {
  final List<MockProject>? projects;
  final List<SavedImage>? savedImages;
  final Function(MockProject)? onProjectTap;
  final Function(SavedImage)? onSavedImageTap;

  const RecentProjectsRow({
    super.key,
    this.projects,
    this.savedImages,
    this.onProjectTap,
    this.onSavedImageTap,
  }) : assert(
          projects != null || savedImages != null,
          'Either projects or savedImages must be provided',
        );

  @override
  Widget build(BuildContext context) {
    // Prioritize saved images if available, otherwise use mock projects
    final itemsCount = savedImages?.length ?? projects?.length ?? 0;

    if (itemsCount == 0) {
      return const SizedBox(height: 90);
    }

    // For saved images, show them in a full-width row with proper spacing
    if (savedImages != null && savedImages!.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: savedImages!.asMap().entries.map((entry) {
            final index = entry.key;
            final savedImage = entry.value;
            
            return Padding(
              padding: EdgeInsets.only(
                right: index < savedImages!.length - 1 ? 12.0 : 0.0,
              ),
              child: GestureDetector(
                onTap: onSavedImageTap != null
                    ? () => onSavedImageTap!(savedImage)
                    : null,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      // Embossed/raised effect with subtle highlights
                      BoxShadow(
                        color: Colors.white.withOpacity(0.1),
                        offset: const Offset(-1, -1),
                        blurRadius: 2,
                        spreadRadius: 0,
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        offset: const Offset(1, 1),
                        blurRadius: 2,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      color: const Color(0xFF2C2C2E), // Dark grey background
                      child: Stack(
                        children: [
                          // Image
                          ImageDisplay(
                            imageFile: File(savedImage.filePath),
                            fit: BoxFit.cover,
                            width: 90,
                            height: 90,
                            cacheWidth: 180,
                            cacheHeight: 180,
                          ),
                          // Subtle gradient overlay for embossed effect
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                stops: const [0.0, 0.3, 1.0],
                                colors: [
                                  Colors.white.withOpacity(0.12), // Light highlight on top-left
                                  Colors.transparent,
                                  Colors.black.withOpacity(0.25), // Dark shadow on bottom-right
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      );
    }

    // For mock projects, keep the horizontal scrolling list
    return SizedBox(
      height: 90,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: itemsCount,
        itemBuilder: (context, index) {
          if (projects != null && projects!.isNotEmpty) {
            final project = projects![index];
            return Padding(
              padding: const EdgeInsets.only(right: 20),
              child: RoundedCard(
                width: 90,
                height: 90,
                borderRadius: 24,
                onTap: onProjectTap != null
                    ? () => onProjectTap!(project)
                    : null,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: ImageDisplay(
                    assetPath: project.thumbnailPath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

