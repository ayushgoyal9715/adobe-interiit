import 'dart:io';
import 'package:native_exif/native_exif.dart';
import '../models/edit_state.dart';

/// Service for storing edit state in EXIF metadata
/// Only works with JPEG and TIFF formats (EXIF-supported formats)
/// For other formats (PNG, etc.), state is not stored
class ExifStateService {
  static const String _stateKey = 'UserComment';
  static const String _jsonPrefix = 'EDIT_STATE:';

  /// Check if image format supports EXIF with detailed logging
  static bool _supportsExif(File imageFile) {
    print('🔍 [EXIF DEBUG] Checking if image supports EXIF...');
    print('   📁 File path: ${imageFile.path}');
    
    final path = imageFile.path.toLowerCase();
    
    // Extract extension (handle multiple dots in filename)
    String? extension;
    if (path.contains('.')) {
      extension = path.split('.').last;
    } else {
      print('   ❌ No file extension found in path');
      print('      Supported formats: .jpg, .jpeg, .tiff, .tif');
      return false;
    }
    
    print('   📄 File extension: $extension');
    
    // Check extension directly (more reliable)
    final supports = extension == 'jpg' || 
                     extension == 'jpeg' || 
                     extension == 'tiff' || 
                     extension == 'tif' ||
                     // Also check with endsWith as backup
                     path.endsWith('.jpg') || 
                     path.endsWith('.jpeg') || 
                     path.endsWith('.tiff') || 
                     path.endsWith('.tif');
    
    if (supports) {
      print('   ✅ Format SUPPORTS EXIF (JPEG/TIFF format detected)');
      if (extension == 'jpg' || extension == 'jpeg') {
        print('      Format: JPEG');
      } else if (extension == 'tiff' || extension == 'tif') {
        print('      Format: TIFF');
      }
    } else {
      print('   ❌ Format does NOT support EXIF (Extension: $extension)');
      print('      Supported formats: .jpg, .jpeg, .tiff, .tif');
      print('      Path endsWith check:');
      print('         .jpg: ${path.endsWith('.jpg')}');
      print('         .jpeg: ${path.endsWith('.jpeg')}');
      print('         .tiff: ${path.endsWith('.tiff')}');
      print('         .tif: ${path.endsWith('.tif')}');
    }
    
    return supports;
  }

  /// Save edit state to EXIF metadata (JPEG/TIFF only)
  /// Returns true if saved, false if format doesn't support EXIF
  static Future<bool> saveState(File imageFile, EditState state) async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🔧 [EXIF DEBUG] Starting EXIF STATE SAVE operation');
    print('═══════════════════════════════════════════════════════════');
    print('📁 Image file: ${imageFile.path}');
    
    // Check file existence
    if (!imageFile.existsSync()) {
      print('❌ [EXIF ERROR] File does not exist!');
      print('   Path: ${imageFile.path}');
      return false;
    }
    print('✅ File exists');
    
    // Check file size
    try {
      final fileSize = await imageFile.length();
      print('📊 File size: ${(fileSize / 1024).toStringAsFixed(2)} KB');
    } catch (e) {
      print('⚠️ [EXIF WARNING] Could not get file size: $e');
    }
    
    // Check format support
    print('');
    print('🔍 Step 1: Checking format support...');
    if (!_supportsExif(imageFile)) {
      print('❌ [EXIF SAVE] Aborted - Format does not support EXIF');
      print('   ℹ️  State will not be saved for this format');
      return false;
    }
    
    try {
      print('');
      print('📝 Step 2: Serializing edit state to JSON...');
      
      // Serialize state to JSON
      final stateJson = state.toJsonString();
      final fullComment = '$_jsonPrefix$stateJson';
      
      print('   ✅ JSON serialization complete');
      print('   📏 JSON size: ${stateJson.length} bytes');
      print('   📏 Full comment size: ${fullComment.length} bytes (including prefix)');
      
      // Check comment size (EXIF UserComment has ~65KB limit)
      print('');
      print('📏 Step 3: Checking size limits...');
      if (fullComment.length > 65000) {
        print('❌ [EXIF ERROR] State too large for EXIF!');
        print('   Current size: ${fullComment.length} bytes');
        print('   Maximum size: 65,000 bytes');
        print('   Excess: ${fullComment.length - 65000} bytes');
        return false;
      }
      print('   ✅ Size check passed (${fullComment.length} / 65,000 bytes used)');
      print('   📊 Usage: ${((fullComment.length / 65000) * 100).toStringAsFixed(2)}%');
      
      // Open EXIF for writing
      print('');
      print('🔓 Step 4: Opening EXIF for writing...');
      print('   Attempting to open: ${imageFile.path}');
      
      final exif = await Exif.fromPath(imageFile.path);
      print('   ✅ EXIF opened successfully');
      
      // Read existing EXIF attributes first (for debugging)
      print('');
      print('📖 Step 5: Reading existing EXIF attributes...');
      try {
        final existingAttributes = await exif.getAttributes();
        print('   ✅ Existing EXIF attributes read');
        print('   📋 Number of existing attributes: ${existingAttributes != null ? existingAttributes.length : 0}');
        
        if (existingAttributes != null && existingAttributes.isNotEmpty) {
          print('   📝 Existing EXIF fields:');
          existingAttributes.forEach((key, value) {
            final valueStr = value.toString();
            final preview = valueStr.length > 50 
                ? '${valueStr.substring(0, 50)}...' 
                : valueStr;
            print('      • $key: $preview');
          });
        }
        
        // Check if UserComment already exists
        final existingComment = existingAttributes?[_stateKey]?.toString();
        if (existingComment != null && existingComment.isNotEmpty) {
          print('   ⚠️  UserComment already exists!');
          print('   📏 Existing comment size: ${existingComment.length} bytes');
          if (existingComment.startsWith(_jsonPrefix)) {
            print('   ✅ Existing comment contains our state data');
          } else {
            print('   ⚠️  Existing comment is from another source');
          }
        } else {
          print('   ℹ️  No existing UserComment found (will create new)');
        }
      } catch (e) {
        print('   ⚠️ [EXIF WARNING] Could not read existing attributes: $e');
        print('   ℹ️  Continuing with write operation...');
      }
      
      // Write to UserComment field
      print('');
      print('✍️  Step 6: Writing state to EXIF UserComment field...');
      print('   Key: $_stateKey');
      print('   Value length: ${fullComment.length} bytes');
      
      await exif.writeAttributes({
        _stateKey: fullComment,
      });
      
      print('   ✅ EXIF write operation completed');
      
      // Verify write by reading back
      print('');
      print('🔍 Step 7: Verifying write operation...');
      try {
        final verifyAttributes = await exif.getAttributes();
        final verifyComment = verifyAttributes?[_stateKey]?.toString();
        
        if (verifyComment != null) {
          if (verifyComment == fullComment) {
            print('   ✅ Verification PASSED - Data matches');
          } else {
            print('   ⚠️  [EXIF WARNING] Verification data mismatch!');
            print('   Expected length: ${fullComment.length}');
            print('   Actual length: ${verifyComment.length}');
          }
          
          if (verifyComment.startsWith(_jsonPrefix)) {
            print('   ✅ Verification PASSED - Prefix found');
          } else {
            print('   ❌ [EXIF ERROR] Verification FAILED - Prefix not found');
          }
        } else {
          print('   ❌ [EXIF ERROR] Verification FAILED - UserComment not found after write');
        }
      } catch (e) {
        print('   ⚠️ [EXIF WARNING] Could not verify write: $e');
      }
      
      // Close EXIF
      print('');
      print('🔒 Step 8: Closing EXIF...');
      await exif.close();
      print('   ✅ EXIF closed successfully');
      
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('✅ [EXIF SUCCESS] State saved to EXIF successfully!');
      print('   File: ${imageFile.path}');
      print('   Field: $_stateKey');
      print('   Size: ${fullComment.length} bytes');
      print('═══════════════════════════════════════════════════════════');
      print('');
      
      return true;
    } catch (e, stackTrace) {
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('❌ [EXIF ERROR] Failed to save EXIF state!');
      print('═══════════════════════════════════════════════════════════');
      print('   Error type: ${e.runtimeType}');
      print('   Error message: $e');
      print('');
      print('   Stack trace:');
      print('   $stackTrace');
      print('═══════════════════════════════════════════════════════════');
      print('');
      // Don't throw - just return false if it fails
      return false;
    }
  }

  /// Load edit state from EXIF metadata (JPEG/TIFF only)
  /// Returns null if format doesn't support EXIF or no state found
  static Future<EditState?> loadState(File imageFile) async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🔍 [EXIF DEBUG] Starting EXIF STATE LOAD operation');
    print('═══════════════════════════════════════════════════════════');
    print('📁 Image file: ${imageFile.path}');
    
    // Check file existence
    if (!imageFile.existsSync()) {
      print('❌ [EXIF ERROR] File does not exist!');
      print('   Path: ${imageFile.path}');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return null;
    }
    print('✅ File exists');
    
    // Check file size
    try {
      final fileSize = await imageFile.length();
      print('📊 File size: ${(fileSize / 1024).toStringAsFixed(2)} KB');
    } catch (e) {
      print('⚠️ [EXIF WARNING] Could not get file size: $e');
    }
    
    // Check format support
    print('');
    print('🔍 Step 1: Checking format support...');
    if (!_supportsExif(imageFile)) {
      print('❌ [EXIF LOAD] Aborted - Format does not support EXIF');
      print('   ℹ️  State cannot be loaded from this format');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return null;
    }
    
    try {
      print('');
      print('🔓 Step 2: Opening EXIF for reading...');
      print('   Attempting to open: ${imageFile.path}');
      
      final exif = await Exif.fromPath(imageFile.path);
      print('   ✅ EXIF opened successfully');
      
      print('');
      print('📖 Step 3: Reading EXIF attributes...');
      
      final attributes = await exif.getAttributes();
      print('   ✅ EXIF attributes read');
      
      if (attributes == null) {
        print('   ⚠️ [EXIF WARNING] Attributes map is null');
        await exif.close();
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF LOAD] No EXIF attributes found');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return null;
      }
      
      print('   📋 Number of EXIF attributes: ${attributes.length}');
      
      if (attributes.isEmpty) {
        print('   ⚠️ [EXIF WARNING] Attributes map is empty');
        print('   ℹ️  This image has no EXIF metadata');
      } else {
        print('   📝 Available EXIF fields:');
        attributes.forEach((key, value) {
          final valueStr = value.toString();
          final preview = valueStr.length > 50 
              ? '${valueStr.substring(0, 50)}...' 
              : valueStr;
          print('      • $key: $preview');
        });
      }
      
      print('');
      print('🔍 Step 4: Looking for UserComment field...');
      
      // Look for our state in UserComment
      final comment = attributes[_stateKey]?.toString();
      
      if (comment == null) {
        print('   ❌ UserComment field not found in EXIF');
        print('   ℹ️  This image has no edit state saved');
        await exif.close();
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF LOAD] No edit state found (no UserComment)');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return null;
      }
      
      print('   ✅ UserComment field found');
      print('   📏 Comment size: ${comment.length} bytes');
      
      // Check if comment is empty
      if (comment.isEmpty) {
        print('   ⚠️  UserComment is empty');
        await exif.close();
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF LOAD] No edit state found (empty UserComment)');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return null;
      }
      
      print('');
      print('🔍 Step 5: Checking for state prefix...');
      print('   Expected prefix: $_jsonPrefix');
      
      if (!comment.startsWith(_jsonPrefix)) {
        print('   ❌ Prefix not found in UserComment');
        print('   📝 Comment preview: ${comment.length > 100 ? comment.substring(0, 100) + "..." : comment}');
        print('   ℹ️  UserComment exists but does not contain our edit state');
        await exif.close();
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF LOAD] No edit state found (prefix mismatch)');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return null;
      }
      
      print('   ✅ Prefix found!');
      
      print('');
      print('📝 Step 6: Extracting JSON data...');
      
      final jsonString = comment.substring(_jsonPrefix.length);
      print('   ✅ JSON extracted');
      print('   📏 JSON size: ${jsonString.length} bytes');
      
      if (jsonString.isEmpty) {
        print('   ⚠️ [EXIF WARNING] JSON string is empty after prefix removal');
        await exif.close();
        print('═══════════════════════════════════════════════════════════');
        print('❌ [EXIF LOAD] No edit state found (empty JSON)');
        print('═══════════════════════════════════════════════════════════');
        print('');
        return null;
      }
      
      print('');
      print('🔧 Step 7: Parsing JSON to EditState object...');
      print('   JSON preview: ${jsonString.length > 200 ? jsonString.substring(0, 200) + "..." : jsonString}');
      
      final state = EditState.fromJsonString(jsonString);
      print('   ✅ JSON parsed successfully');
      
      // Log what was loaded
      print('');
      print('📋 Step 8: Parsed state contents:');
      if (state.spotlight != null) {
        print('   ✅ Spotlight state found');
        print('      • Target: (${state.spotlight!.targetX}, ${state.spotlight!.targetY}, ${state.spotlight!.targetZ})');
        print('      • Light: (${state.spotlight!.lightX}, ${state.spotlight!.lightY}, ${state.spotlight!.lightZ})');
        print('      • Cone Angle: ${state.spotlight!.coneAngle}°');
        print('      • Intensity: ${state.spotlight!.intensity}');
      }
      if (state.tunnelLighting != null) {
        print('   ✅ Tunnel lighting state found');
        print('      • Target Depth: ${state.tunnelLighting!.targetDepth}');
        print('      • Intensity: ${state.tunnelLighting!.intensity}');
      }
      if (state.zoneLighting != null) {
        print('   ✅ Zone lighting state found');
        print('      • Center: ${state.zoneLighting!.center}');
        print('      • Bandwidth: ${state.zoneLighting!.bandwidth}');
      }
      if (state.focus != null) {
        print('   ✅ Focus state found');
      }
      if (state.spotlight == null && 
          state.tunnelLighting == null && 
          state.zoneLighting == null && 
          state.focus == null) {
        print('   ⚠️  No edit state components found (empty state)');
      }
      
      if (state.lastModified != null) {
        print('   📅 Last modified: ${state.lastModified}');
      }
      if (state.appVersion != null) {
        print('   📱 App version: ${state.appVersion}');
      }
      
      print('');
      print('🔒 Step 9: Closing EXIF...');
      await exif.close();
      print('   ✅ EXIF closed successfully');
      
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('✅ [EXIF SUCCESS] State loaded from EXIF successfully!');
      print('   File: ${imageFile.path}');
      print('   State restored: ${state.spotlight != null || state.tunnelLighting != null || state.zoneLighting != null}');
      print('═══════════════════════════════════════════════════════════');
      print('');
      
      return state;
    } catch (e, stackTrace) {
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('❌ [EXIF ERROR] Failed to load EXIF state!');
      print('═══════════════════════════════════════════════════════════');
      print('   Error type: ${e.runtimeType}');
      print('   Error message: $e');
      print('');
      print('   Stack trace:');
      print('   $stackTrace');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return null;
    }
  }

  /// Check if edit state exists in EXIF
  static Future<bool> hasState(File imageFile) async {
    print('🔍 [EXIF DEBUG] Checking if state exists...');
    print('   File: ${imageFile.path}');
    
    if (!_supportsExif(imageFile)) {
      print('   ❌ Format does not support EXIF');
      return false;
    }

    try {
      final state = await loadState(imageFile);
      final exists = state != null;
      
      if (exists) {
        print('   ✅ State exists in EXIF');
      } else {
        print('   ❌ No state found in EXIF');
      }
      
      return exists;
    } catch (e) {
      print('   ❌ Error checking state: $e');
      return false;
    }
  }

  /// Delete edit state from EXIF (clear UserComment)
  static Future<bool> deleteState(File imageFile) async {
    print('');
    print('═══════════════════════════════════════════════════════════');
    print('🗑️  [EXIF DEBUG] Starting EXIF STATE DELETE operation');
    print('═══════════════════════════════════════════════════════════');
    print('📁 Image file: ${imageFile.path}');
    
    if (!_supportsExif(imageFile)) {
      print('❌ [EXIF DELETE] Aborted - Format does not support EXIF');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return false;
    }

    try {
      print('');
      print('🔓 Step 1: Opening EXIF for writing...');
      final exif = await Exif.fromPath(imageFile.path);
      print('   ✅ EXIF opened successfully');
      
      print('');
      print('✍️  Step 2: Clearing UserComment field...');
      await exif.writeAttributes({
        _stateKey: '',
      });
      print('   ✅ UserComment cleared');
      
      print('');
      print('🔒 Step 3: Closing EXIF...');
      await exif.close();
      print('   ✅ EXIF closed successfully');
      
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('✅ [EXIF SUCCESS] State deleted from EXIF successfully!');
      print('   File: ${imageFile.path}');
      print('═══════════════════════════════════════════════════════════');
      print('');
      
      return true;
    } catch (e, stackTrace) {
      print('');
      print('═══════════════════════════════════════════════════════════');
      print('❌ [EXIF ERROR] Failed to delete EXIF state!');
      print('═══════════════════════════════════════════════════════════');
      print('   Error type: ${e.runtimeType}');
      print('   Error message: $e');
      print('');
      print('   Stack trace:');
      print('   $stackTrace');
      print('═══════════════════════════════════════════════════════════');
      print('');
      return false;
    }
  }
}
