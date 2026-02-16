import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/saved_image.dart';

/// Service to manage saved images tracking
/// Uses local file storage to persist saved image metadata
class SavedImagesService {
  static const String _fileName = 'saved_images.json';
  static SavedImagesService? _instance;

  SavedImagesService._internal();

  factory SavedImagesService() {
    _instance ??= SavedImagesService._internal();
    return _instance!;
  }

  /// Get the file path for saved images data
  Future<File> _getSavedImagesFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$_fileName');
  }

  /// Load all saved images from storage
  Future<List<SavedImage>> loadSavedImages() async {
    try {
      final file = await _getSavedImagesFile();
      if (!await file.exists()) {
        return [];
      }

      final jsonString = await file.readAsString();
      final List<dynamic> jsonList = json.decode(jsonString);
      
      return jsonList
          .map((json) => SavedImage.fromJson(json as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.savedAt.compareTo(a.savedAt)); // Most recent first
    } catch (e) {
      print('[SavedImagesService] Error loading saved images: $e');
      return [];
    }
  }

  /// Save a new image to the list
  Future<bool> addSavedImage(SavedImage savedImage) async {
    try {
      final images = await loadSavedImages();
      
      // Check if image with same ID already exists
      if (images.any((img) => img.id == savedImage.id)) {
        // Update existing
        final index = images.indexWhere((img) => img.id == savedImage.id);
        images[index] = savedImage;
      } else {
        // Add new
        images.add(savedImage);
      }

      // Sort by most recent first
      images.sort((a, b) => b.savedAt.compareTo(a.savedAt));

      return await _saveImages(images);
    } catch (e) {
      print('[SavedImagesService] Error adding saved image: $e');
      return false;
    }
  }

  /// Save multiple images
  Future<bool> _saveImages(List<SavedImage> images) async {
    try {
      final file = await _getSavedImagesFile();
      final jsonList = images.map((img) => img.toJson()).toList();
      final jsonString = json.encode(jsonList);
      await file.writeAsString(jsonString);
      return true;
    } catch (e) {
      print('[SavedImagesService] Error saving images: $e');
      return false;
    }
  }

  /// Get recent saved images (most recent first)
  Future<List<SavedImage>> getRecentImages({int limit = 10}) async {
    print('[SavedImagesService] Loading recent images (limit: $limit)...');
    final images = await loadSavedImages();
    print('[SavedImagesService] Loaded ${images.length} total saved images from storage');
    
    // Filter out images that no longer exist on disk
    final validImages = <SavedImage>[];
    for (final image in images) {
      try {
        final file = File(image.filePath);
        final exists = await file.exists();
        print('[SavedImagesService] Checking image: ${image.filePath}');
        print('   Exists: $exists');
        
        if (exists) {
          validImages.add(image);
          print('   ✅ Valid image added');
        } else {
          print('   ❌ File not found, skipping');
        }
      } catch (e) {
        print('[SavedImagesService] Error checking image ${image.filePath}: $e');
        // Skip invalid paths
        continue;
      }
    }

    print('[SavedImagesService] Valid images: ${validImages.length}');
    print('[SavedImagesService] Invalid/removed images: ${images.length - validImages.length}');

    // Update saved list if any images were removed
    if (validImages.length != images.length) {
      print('[SavedImagesService] Updating saved images list (removed ${images.length - validImages.length} invalid entries)');
      await _saveImages(validImages);
    }

    final recentImages = validImages.take(limit).toList();
    print('[SavedImagesService] Returning ${recentImages.length} recent images');
    for (var i = 0; i < recentImages.length; i++) {
      print('   ${i + 1}. ${recentImages[i].filePath} (saved: ${recentImages[i].savedAt})');
    }

    return recentImages;
  }
  
  /// Debug method to print all saved images
  Future<void> debugPrintAllSavedImages() async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🔍 [DEBUG] All Saved Images:');
    print('═══════════════════════════════════════════════════════════');
    
    final images = await loadSavedImages();
    print('Total saved images: ${images.length}');
    print('');
    
    for (var i = 0; i < images.length; i++) {
      final image = images[i];
      print('${i + 1}. Image ID: ${image.id}');
      print('   Name: ${image.name}');
      print('   Path: ${image.filePath}');
      print('   Saved at: ${image.savedAt}');
      print('   Size: ${image.fileSize} bytes');
      
      // Check if file exists
      try {
        final file = File(image.filePath);
        final exists = await file.exists();
        print('   File exists: $exists');
        if (exists) {
          final size = await file.length();
          print('   Actual file size: $size bytes');
        }
      } catch (e) {
        print('   Error checking file: $e');
      }
      print('');
    }
    
    print('═══════════════════════════════════════════════════════════');
    print('');
  }

  /// Remove a saved image from tracking
  Future<bool> removeSavedImage(String id) async {
    try {
      final images = await loadSavedImages();
      images.removeWhere((img) => img.id == id);
      return await _saveImages(images);
    } catch (e) {
      print('[SavedImagesService] Error removing saved image: $e');
      return false;
    }
  }

  /// Clear all saved images
  Future<bool> clearAll() async {
    try {
      final file = await _getSavedImagesFile();
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (e) {
      print('[SavedImagesService] Error clearing saved images: $e');
      return false;
    }
  }

  /// Get the saved images file path (for debugging)
  Future<String> getSavedImagesFilePath() async {
    final file = await _getSavedImagesFile();
    return file.path;
  }
}

