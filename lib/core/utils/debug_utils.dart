import 'dart:io';
import '../services/saved_images_service.dart';
import '../models/saved_image.dart';

/// Debug utilities for troubleshooting saved images
class DebugUtils {
  /// Print all saved images to console (for debugging)
  /// Call this from anywhere to see what images are tracked
  static Future<void> debugSavedImages() async {
    await SavedImagesService().debugPrintAllSavedImages();
  }
  
  /// Test function to verify save tracking works
  static Future<void> testSaveTracking() async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🧪 [TEST] Testing save tracking system...');
    print('═══════════════════════════════════════════════════════════');
    
    try {
      // Get current saved images count
      final currentImages = await SavedImagesService().getRecentImages();
      print('📊 Current saved images count: ${currentImages.length}');
      
      if (currentImages.isNotEmpty) {
        print('📸 Found saved images:');
        for (var i = 0; i < currentImages.length; i++) {
          final img = currentImages[i];
          print('   ${i + 1}. ${img.filePath}');
          final file = File(img.filePath);
          print('      Exists: ${await file.exists()}');
        }
      } else {
        print('⚠️  No saved images found yet');
        print('   Try saving an image from Spatial Edit or Catalogue screen');
      }
      
      print('✅ Save tracking system is accessible');
      print('═══════════════════════════════════════════════════════════');
      print('');
    } catch (e) {
      print('❌ Error accessing save tracking system: $e');
      print('═══════════════════════════════════════════════════════════');
      print('');
    }
  }
}

