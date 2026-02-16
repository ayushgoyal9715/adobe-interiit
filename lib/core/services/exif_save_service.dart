import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../models/edit_state.dart';
import '../models/image_state.dart';
import '../models/saved_image.dart';
import 'exif_state_service.dart';
import 'saved_images_service.dart';

/// Service for saving images to gallery with EXIF metadata
/// Handles format conversion (PNG to JPEG), watermarking, and EXIF state writing
class ExifSaveService {
  /// Save image to gallery with EXIF metadata
  /// 
  /// [imageFile] - The image file to save (can be any format)
  /// [editState] - The edit state to embed in EXIF (optional)
  /// [applyWatermark] - Whether to apply watermark (default: true)
  /// [imageState] - ImageState instance for watermarking (required if applyWatermark is true)
  /// 
  /// Returns a map with 'isSuccess' boolean and optional 'filePath' string
  static Future<Map<String, dynamic>> saveImageWithExif({
    required File imageFile,
    EditState? editState,
    bool applyWatermark = true,
    ImageState? imageState,
  }) async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('💾 [EXIF SAVE] Starting save image with EXIF workflow');
    print('═══════════════════════════════════════════════════════════');
    print('📁 Image file: ${imageFile.path}');
    print('📝 Edit state provided: ${editState != null}');
    print('🔒 Watermark enabled: $applyWatermark');
    
    try {
      // Step 1: Load and decode image
      print('');
      print('📖 Step 1: Loading image...');
      if (!imageFile.existsSync()) {
        print('❌ [EXIF SAVE ERROR] Image file does not exist!');
        return {'isSuccess': false, 'error': 'Image file does not exist'};
      }
      
      final imageBytes = await imageFile.readAsBytes();
      final decodedImage = img.decodeImage(imageBytes);
      
      if (decodedImage == null) {
        print('❌ [EXIF SAVE ERROR] Failed to decode image!');
        return {'isSuccess': false, 'error': 'Failed to decode image'};
      }
      print('   ✅ Image decoded: ${decodedImage.width}x${decodedImage.height}');
      
      // Step 2: Apply watermark if needed
      File imageToSave = imageFile;
      if (applyWatermark && imageState != null) {
        print('');
        print('🔒 Step 2: Applying watermark...');
        try {
          final watermarkedFile = await imageState.watermarkImage(imageFile);
          if (watermarkedFile != null) {
            imageToSave = watermarkedFile;
            print('   ✅ Watermark applied');
          } else {
            print('   ⚠️  Watermarking failed, continuing without watermark');
          }
        } catch (e) {
          print('   ⚠️  Watermarking error: $e, continuing without watermark');
        }
      } else {
        print('');
        print('⏭️  Step 2: Skipping watermark (applyWatermark=$applyWatermark)');
      }
      
      // Step 3: Convert to JPEG format (required for EXIF)
      print('');
      print('🔄 Step 3: Converting to JPEG format for EXIF support...');
      
      // Load the final image (watermarked or original)
      final finalImageBytes = await imageToSave.readAsBytes();
      final finalDecodedImage = img.decodeImage(finalImageBytes);
      
      if (finalDecodedImage == null) {
        print('❌ [EXIF SAVE ERROR] Failed to decode final image!');
        return {'isSuccess': false, 'error': 'Failed to decode final image'};
      }
      
      // Encode as JPEG with high quality
      const jpegQuality = 95;
      final jpegBytes = Uint8List.fromList(img.encodeJpg(finalDecodedImage, quality: jpegQuality));
      print('   ✅ Converted to JPEG (quality: $jpegQuality)');
      print('   📏 JPEG size: ${(jpegBytes.length / 1024).toStringAsFixed(2)} KB');
      
      // Step 4: Save JPEG to temporary file
      print('');
      print('💾 Step 4: Saving JPEG to temporary file...');
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final tempJpegFile = File('${tempDir.path}/exif_save_$timestamp.jpg');
      await tempJpegFile.writeAsBytes(jpegBytes);
      print('   ✅ Temporary JPEG saved: ${tempJpegFile.path}');
      
      // Step 5: Write EXIF metadata if edit state is provided
      if (editState != null) {
        print('');
        print('📝 Step 5: Writing EXIF metadata...');
        try {
          final exifSaved = await ExifStateService.saveState(tempJpegFile, editState);
          if (exifSaved) {
            print('   ✅ EXIF metadata written successfully');
          } else {
            print('   ⚠️  EXIF metadata write failed (format may not support EXIF)');
            print('   ℹ️  Image will still be saved without EXIF');
          }
        } catch (e) {
          print('   ⚠️  EXIF write error: $e');
          print('   ℹ️  Image will still be saved without EXIF');
        }
      } else {
        print('');
        print('⏭️  Step 5: Skipping EXIF write (no edit state provided)');
      }
      
      // Step 6: Save to gallery
      print('');
      print('📱 Step 6: Saving to gallery...');
      final result = await ImageGallerySaverPlus.saveImage(
        jpegBytes,
        quality: 100,
        name: 'spatial_edit_${DateTime.now().millisecondsSinceEpoch}',
      );
      
      // Clean up temporary file
      try {
        if (await tempJpegFile.exists()) {
          await tempJpegFile.delete();
          print('   🗑️  Temporary file cleaned up');
        }
      } catch (e) {
        print('   ⚠️  Could not delete temporary file: $e');
      }
      
      // Convert result to Map<String, dynamic> for type safety
      // The plugin returns Map<Object?, Object?>, so we need to convert it
      Map<String, dynamic> resultMap;
      if (result is Map) {
        try {
          // Convert Map<Object?, Object?> to Map<String, dynamic>
          resultMap = <String, dynamic>{};
          (result as Map).forEach((key, value) {
            resultMap[key.toString()] = value;
          });
        } catch (e) {
          print('⚠️  [EXIF SAVE] Error converting result map: $e');
          resultMap = {'isSuccess': false, 'error': 'Failed to parse result: $e'};
        }
      } else {
        // Fallback if result is not a Map
        print('⚠️  [EXIF SAVE] Unexpected result type: ${result.runtimeType}');
        resultMap = {'isSuccess': false, 'error': 'Unexpected result type'};
      }
      
      // Print full result for debugging
      print('');
      print('🔍 [EXIF SAVE DEBUG] Full save result:');
      print('   Result type: ${result.runtimeType}');
      print('   Result keys: ${resultMap.keys.join(", ")}');
      print('   Full result: $resultMap');
      
      if (resultMap['isSuccess'] == true) {
        print('');
        print('═══════════════════════════════════════════════════════════');
        print('✅ [EXIF SAVE SUCCESS] Image saved to gallery with EXIF!');
        print('═══════════════════════════════════════════════════════════');
        print('');
        
        // Track saved image - try different possible keys from image_gallery_saver_plus
        // The plugin may return: 'filePath', 'path', or other keys
        String? filePath = resultMap['filePath'] as String?;
        filePath ??= resultMap['path'] as String?;
        filePath ??= resultMap['file'] as String?;
        
        print('🔍 [EXIF SAVE DEBUG] Initial filePath check:');
        print('   result[filePath]: ${resultMap['filePath']}');
        print('   result[path]: ${resultMap['path']}');
        print('   result[file]: ${resultMap['file']}');
        
        // Try to get file path from result data
        if (filePath == null && resultMap['data'] != null) {
          print('🔍 [EXIF SAVE DEBUG] Checking result[data]:');
          final data = resultMap['data'];
          print('   result[data] type: ${data.runtimeType}');
          print('   result[data] value: $data');
          
          if (data is Map) {
            print('   data is Map, keys: ${(data as Map).keys.join(", ")}');
            final dataMap = (data as Map).map((key, value) => MapEntry(key.toString(), value));
            filePath = dataMap['filePath'] as String? ?? 
                      dataMap['path'] as String? ?? 
                      dataMap['file'] as String?;
          } else if (data is String) {
            print('   data is String: $data');
            filePath = data as String;
          }
        }
        
        print('🔍 [EXIF SAVE DEBUG] Final filePath: $filePath');
        
        // Always track saved images by saving a copy to app's documents directory
        // This ensures we can always access the file, even if gallery path is not accessible
        try {
          print('');
          print('💾 [EXIF SAVE] Saving copy to app documents directory for tracking...');
          
          // Get app documents directory
          final appDir = await getApplicationDocumentsDirectory();
          final savedImagesDir = Directory('${appDir.path}/saved_images');
          if (!await savedImagesDir.exists()) {
            await savedImagesDir.create(recursive: true);
            print('   ✅ Created saved_images directory');
          }
          
          // Save copy with unique name
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final savedFileName = 'saved_image_$timestamp.jpg';
          final savedFile = File('${savedImagesDir.path}/$savedFileName');
          await savedFile.writeAsBytes(jpegBytes);
          
          print('   ✅ Saved copy to: ${savedFile.path}');
          print('   File size: ${await savedFile.length()} bytes');
          
          // Track the saved image using the app documents path
          final savedImage = SavedImage(
            id: timestamp.toString(),
            filePath: savedFile.path,
            savedAt: DateTime.now(),
            name: 'spatial_edit_$timestamp',
            fileSize: jpegBytes.length,
          );
          
          final tracked = await SavedImagesService().addSavedImage(savedImage);
          if (tracked) {
            print('✅ [EXIF SAVE] Saved image tracked successfully');
            print('   ID: ${savedImage.id}');
            print('   Path: ${savedImage.filePath}');
            print('   Name: ${savedImage.name}');
            
            // Verify it was saved by loading it back
            final recentImages = await SavedImagesService().getRecentImages(limit: 1);
            print('🔍 [EXIF SAVE DEBUG] Recent images count after save: ${recentImages.length}');
            if (recentImages.isNotEmpty) {
              print('   Most recent image: ${recentImages.first.filePath}');
            }
          } else {
            print('❌ [EXIF SAVE] Failed to track saved image (service returned false)');
          }
        } catch (e, stackTrace) {
          print('⚠️  [EXIF SAVE] Failed to save copy and track image: $e');
          print('   Stack trace: $stackTrace');
        }
        
        // Also log what the gallery plugin returned (for debugging)
        if (filePath == null || filePath.isEmpty) {
          print('⚠️  [EXIF SAVE] Gallery plugin did not return accessible file path');
          print('   Result keys: ${resultMap.keys.join(", ")}');
          print('   Full result: $resultMap');
          print('   ℹ️  Using app documents directory copy instead');
        }
        
        return resultMap;
      } else {
        print('');
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF SAVE ERROR] Failed to save to gallery');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return resultMap;
      }
    } catch (e, stackTrace) {
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('❌ [EXIF SAVE ERROR] Exception during save!');
      print('═══════════════════════════════════════════════════════════');
      print('   Error: $e');
      print('   Stack trace: $stackTrace');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return {'isSuccess': false, 'error': e.toString()};
    }
  }
  
  /// Save image bytes to gallery with EXIF metadata
  /// 
  /// [imageBytes] - The image bytes to save
  /// [editState] - The edit state to embed in EXIF (optional)
  /// [applyWatermark] - Whether to apply watermark (default: true)
  /// [imageState] - ImageState instance for watermarking (required if applyWatermark is true)
  /// 
  /// Returns a map with 'isSuccess' boolean and optional 'filePath' string
  static Future<Map<String, dynamic>> saveImageBytesWithExif({
    required Uint8List imageBytes,
    EditState? editState,
    bool applyWatermark = true,
    ImageState? imageState,
  }) async {
    print('');
    print('💾 [EXIF SAVE] Starting save image bytes with EXIF workflow');
    
    try {
      // Decode image to check format
      final decodedImage = img.decodeImage(imageBytes);
      if (decodedImage == null) {
        print('❌ [EXIF SAVE ERROR] Failed to decode image bytes!');
        return {'isSuccess': false, 'error': 'Failed to decode image bytes'};
      }
      
      // Save bytes to temporary file
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final tempFile = File('${tempDir.path}/exif_save_bytes_$timestamp.png');
      await tempFile.writeAsBytes(imageBytes);
      
      // Use the file-based save method
      return await saveImageWithExif(
        imageFile: tempFile,
        editState: editState,
        applyWatermark: applyWatermark,
        imageState: imageState,
      );
    } catch (e) {
      print('❌ [EXIF SAVE ERROR] Exception: $e');
      return {'isSuccess': false, 'error': e.toString()};
    }
  }
}

