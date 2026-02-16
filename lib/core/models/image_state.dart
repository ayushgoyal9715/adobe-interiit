// Assumptions:
// - Singleton pattern for managing selected image state
// - Uses ValueNotifier for reactive updates
// - Stores File path for the selected image
// - Stores mask data for object segmentation

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../utils/image_utils.dart';
import '../services/blind_watermark_service.dart';
import '../services/sam_service.dart';
import '../services/exif_state_service.dart';
import 'edit_state.dart';

class MaskData {
  final String id;
  final List<List<bool>> mask;
  final DateTime createdAt;

  MaskData({
    required this.id,
    required this.mask,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}

class ImageState extends ChangeNotifier {
  static final ImageState _instance = ImageState._internal();
  factory ImageState() => _instance;
  ImageState._internal();

  File? _selectedImage;
  File? _originalImage; // Store original unwatermarked image
  File? _processedImage;
  List<MaskData> _masks = [];
  Uint8List? _maskedImageBytes;
  int _maskIdCounter = 0;
  bool _isResizing = false;
  
  // Undo/Redo history
  final List<File?> _historyStack = [];
  int _historyIndex = -1; // -1 means at original image (no processed image)
  
  // EXIF state loaded from image metadata
  EditState? _loadedEditState;
  
  // Watermark service
  final BlindWatermarkService _watermarkService = BlindWatermarkService(
    passwordImg: 1,
    passwordWm: 1,
  );
  static const String _defaultWatermarkText = 'fuck off dsgjah';

  File? get selectedImage => _selectedImage;
  File? get originalImage => _originalImage; // Get original unwatermarked image
  File? get processedImage => _processedImage;
  List<MaskData> get masks => List.unmodifiable(_masks);
  Uint8List? get maskedImageBytes => _maskedImageBytes;
  EditState? get loadedEditState => _loadedEditState; // Get loaded EXIF edit state
  bool get isResizing => _isResizing;
  
  bool get canUndo {
    // Can undo if we're not at the original image (index 0)
    // History structure: [original at index 0, edit1 at index 1, edit2 at index 2, ...]
    
    if (_historyStack.isEmpty) {
      return false; // No history
    }
    
    // If processedImage is null (we committed), we're showing selectedImage
    // which is the committed image at the last index
    if (_processedImage == null) {
      // Can undo if there's more than just the original (length > 1)
      return _historyStack.length > 1;
    }
    
    // Otherwise, can undo if we're past the original (index > 0)
    return _historyIndex > 0;
  }
  
  bool get canRedo {
    // Can redo if we're not at the latest state
    if (_historyStack.isEmpty) {
      return false; // No history
    }
    
    // Can redo if we're not at the end of history
    // Even if processedImage is null (we undid to index 0), we can redo if there are more items
    return _historyIndex < _historyStack.length - 1;
  }

  // Legacy getter for backward compatibility
  List<List<bool>>? get mask {
    if (_masks.isEmpty) return null;
    return getAllMasks();
  }

  Future<void> setSelectedImage(File? image) async {
    if (image == null) {
      _selectedImage = null;
      _processedImage = null; // Clear processed image when new image is selected
      _masks.clear();
      _maskIdCounter = 0;
      _maskedImageBytes = null;
      _historyStack.clear();
      _historyIndex = -1;
      _loadedEditState = null; // Clear loaded EXIF state
      _isResizing = false;
      notifyListeners();
      return;
    }

    // Set image immediately with original file so UI can render
    _selectedImage = image;
    // Store original image
    _originalImage = image;
    
    // Clear processed state
    _processedImage = null; // Clear processed image when new image is selected
    _masks.clear();
    _maskIdCounter = 0;
    _maskedImageBytes = null;
    _historyStack.clear();
    _historyIndex = -1;
    
    // Notify listeners immediately so UI can render
    notifyListeners();

    // Start resize operation in isolate (non-blocking)
    _isResizing = true;
    notifyListeners();
    
    try {
      // Resize to 1080p max if needed (runs in isolate)
      final resizedPath = await compute(resizeImageTo1080pIsolate, image.path);
      
      if (resizedPath != null) {
        final resizedFile = File(resizedPath);
        if (await resizedFile.exists()) {
          _selectedImage = resizedFile;
          notifyListeners();
        }
      }
      // If resizedPath is null, either no resize needed or error occurred
      // In both cases, keep using original image
    } catch (e) {
      print('[ImageState] Error resizing image: $e');
      // Keep using original image on error
    } finally {
      _isResizing = false;
      notifyListeners();
    }
    
    // Load EXIF state from image metadata (fire-and-forget, don't block)
    _loadExifState(image);

    // Initialize SAM session immediately for faster segmentation later
    // Fire-and-forget - don't block image selection
    _initializeSAMSession();
  }

  /// Load EXIF edit state from image file
  /// This is called automatically when an image is selected
  Future<void> _loadExifState(File imageFile) async {
    try {
      print('[ImageState] Loading EXIF state from image...');
      final loadedState = await ExifStateService.loadState(imageFile);
      if (loadedState != null) {
        _loadedEditState = loadedState;
        print('[ImageState] ✅ EXIF state loaded successfully');
        print('   Spotlight: ${loadedState.spotlight != null}');
        print('   Area Spotlight: ${loadedState.areaSpotlight != null}');
        print('   Tunnel Lighting: ${loadedState.tunnelLighting != null}');
        print('   Zone Lighting: ${loadedState.zoneLighting != null}');
        print('   Focus: ${loadedState.focus != null}');
        notifyListeners(); // Notify listeners that state was loaded
      } else {
        print('[ImageState] ℹ️  No EXIF state found in image');
        _loadedEditState = null;
      }
    } catch (e) {
      print('[ImageState] ⚠️  Error loading EXIF state: $e');
      _loadedEditState = null;
      // Don't throw - allow image selection to continue even if EXIF load fails
    }
  }

  /// Initialize SAM session for the current image (called once per image upload)
  /// This pre-computes embeddings so segmentation is fast when user taps
  Future<void> _initializeSAMSession() async {
    if (_selectedImage == null) return;

    try {
      print('[ImageState] Pre-initializing SAM session for uploaded image...');
      final samService = SamService();
      await samService.initialize();
      await samService.initSession(_selectedImage!);
      print('[ImageState] SAM session initialized successfully');
    } catch (e) {
      print('[ImageState] Error initializing SAM session: $e');
      // Don't throw - allow user to continue even if SAM init fails
      // SAM will try to initialize again when user taps for segmentation
    }
  }


  void setProcessedImage(File? image) {
    // If we're not at the end of history, remove future history (can't redo after new edit)
    // But if _processedImage is null (we committed), we're effectively at the end of history
    // So we need to check if we're at the end based on whether processedImage is null
    final effectiveIndex = _processedImage == null 
        ? (_historyStack.isNotEmpty ? _historyStack.length - 1 : -1)
        : _historyIndex;
    
    if (effectiveIndex >= 0 && effectiveIndex < _historyStack.length - 1) {
      _historyStack.removeRange(effectiveIndex + 1, _historyStack.length);
    }
    
    // Add original/current base image to history if this is the first processed image
    // or if we just committed (processedImage is null)
    if ((_historyIndex == -1 || _processedImage == null) && _selectedImage != null) {
      // If history is empty, add the original selected image
      if (_historyStack.isEmpty) {
        _historyStack.add(_selectedImage);
        _historyIndex = 0;
      } else {
        // History exists, we're adding a new edit on top of committed state
        // The current selectedImage is already in history at the last index
        // So we don't need to add it again, just update index
        _historyIndex = _historyStack.length - 1;
      }
    }
    
    // Add new processed image to history
    _historyStack.add(image);
    _historyIndex = _historyStack.length - 1;
    _processedImage = image;
    notifyListeners();
  }

  void undo() {
    if (!canUndo) return;
    
    // Determine current effective index
    int currentIndex;
    if (_processedImage == null && _historyStack.isNotEmpty) {
      // We're showing selectedImage (committed image), which is at the last index
      currentIndex = _historyStack.length - 1;
    } else {
      currentIndex = _historyIndex;
    }
    
    // Move back one step
    currentIndex--;
    
    // Ensure we don't go below 0 (original image)
    if (currentIndex < 0) {
      currentIndex = 0;
    }
    
    // Update state based on new index
    if (currentIndex == 0) {
      // Back to original image
      _processedImage = null;
      if (_historyStack.isNotEmpty) {
        _selectedImage = _historyStack[0];
      }
      _historyIndex = 0; // Track that we're at original
    } else if (currentIndex > 0 && currentIndex < _historyStack.length) {
      // At an intermediate edit
      _processedImage = _historyStack[currentIndex];
      _historyIndex = currentIndex;
    }
    
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    
    // Determine current effective index
    int currentIndex;
    if (_processedImage == null) {
      // We're at index 0 (original image), move forward to index 1
      currentIndex = _historyIndex;
    } else {
      currentIndex = _historyIndex;
    }
    
    // Move forward one step
    currentIndex++;
    
    // Ensure we don't go beyond the last index
    if (currentIndex >= _historyStack.length) {
      currentIndex = _historyStack.length - 1;
    }
    
    // Update state
    if (currentIndex < _historyStack.length) {
      _processedImage = _historyStack[currentIndex];
      _historyIndex = currentIndex;
    }
    
    notifyListeners();
  }

  /// Commits the current processed image as the new base image
  /// This allows stacking edits on top of previous edits
  /// [clearHistory] if true, clears undo/redo history to start fresh from the new base
  void commitProcessedImageAsBase({bool clearHistory = false}) {
    if (_processedImage != null) {
      // Update selected image to the processed image (new base for next edit)
      _selectedImage = _processedImage;
      
      // Reset processedImage to null so next edit starts from selectedImage
      _processedImage = null;
      
      // Clear history if requested (for commit-on-save workflow)
      if (clearHistory) {
        _historyStack.clear();
        _historyIndex = -1;
      }
      
      notifyListeners();
    }
  }

  // Legacy method for backward compatibility
  void setMask(List<List<bool>> mask) {
    _masks.clear();
    _maskIdCounter = 0;
    addMask(mask);
  }

  String addMask(List<List<bool>> mask) {
    final id = 'mask_${_maskIdCounter++}';
    _masks.add(MaskData(id: id, mask: mask));
    notifyListeners();
    return id;
  }

  bool removeMask(String id) {
    final initialLength = _masks.length;
    _masks.removeWhere((m) => m.id == id);
    final removed = initialLength > _masks.length;
    if (removed) {
      notifyListeners();
    }
    return removed;
  }

  List<String> getMaskIdsAtPoint(double x, double y) {
    final List<String> maskIds = [];
    for (final maskData in _masks) {
      final mask = maskData.mask;
      final maskY = y.toInt();
      final maskX = x.toInt();
      if (maskY >= 0 &&
          maskY < mask.length &&
          maskX >= 0 &&
          maskX < mask[maskY].length &&
          mask[maskY][maskX]) {
        maskIds.add(maskData.id);
      }
    }
    return maskIds;
  }

  List<List<bool>>? getAllMasks() {
    if (_masks.isEmpty) return null;

    // Find max dimensions
    int maxHeight = 0;
    int maxWidth = 0;
    for (final maskData in _masks) {
      if (maskData.mask.isNotEmpty) {
        maxHeight = maxHeight > maskData.mask.length
            ? maxHeight
            : maskData.mask.length;
        if (maskData.mask[0].isNotEmpty) {
          maxWidth = maxWidth > maskData.mask[0].length
              ? maxWidth
              : maskData.mask[0].length;
        }
      }
    }

    if (maxHeight == 0 || maxWidth == 0) return null;

    // Combine all masks using OR operation
    final combined = List.generate(
      maxHeight,
      (_) => List<bool>.filled(maxWidth, false),
    );

    for (final maskData in _masks) {
      final mask = maskData.mask;
      for (int y = 0; y < mask.length && y < maxHeight; y++) {
        for (int x = 0; x < mask[y].length && x < maxWidth; x++) {
          if (mask[y][x]) {
            combined[y][x] = true;
          }
        }
      }
    }

    return combined;
  }

  void eraseMaskAtPoint(String maskId, double x, double y, double radius) {
    final maskData = _masks.firstWhere(
      (m) => m.id == maskId,
      orElse: () => throw Exception('Mask not found'),
    );

    final mask = maskData.mask;
    final centerY = y.toInt();
    final centerX = x.toInt();
    final radiusInt = radius.toInt();

    for (int dy = -radiusInt; dy <= radiusInt; dy++) {
      for (int dx = -radiusInt; dx <= radiusInt; dx++) {
        final distance = (dx * dx + dy * dy).toDouble();
        if (distance <= radius * radius) {
          final py = centerY + dy;
          final px = centerX + dx;
          if (py >= 0 &&
              py < mask.length &&
              px >= 0 &&
              px < mask[py].length) {
            mask[py][px] = false;
          }
        }
      }
    }

    notifyListeners();
  }

  void eraseMaskAlongPath(String maskId, List<Offset> path, double radius) {
    final maskData = _masks.firstWhere(
      (m) => m.id == maskId,
      orElse: () => throw Exception('Mask not found'),
    );

    final mask = maskData.mask;
    final radiusInt = radius.toInt();

    for (final point in path) {
      final centerY = point.dy.toInt();
      final centerX = point.dx.toInt();

      for (int dy = -radiusInt; dy <= radiusInt; dy++) {
        for (int dx = -radiusInt; dx <= radiusInt; dx++) {
          final distance = (dx * dx + dy * dy).toDouble();
          if (distance <= radius * radius) {
            final py = centerY + dy;
            final px = centerX + dx;
            if (py >= 0 &&
                py < mask.length &&
                px >= 0 &&
                px < mask[py].length) {
              mask[py][px] = false;
            }
          }
        }
      }
    }

    notifyListeners();
  }

  void setMaskedImageBytes(Uint8List bytes) {
    _maskedImageBytes = bytes;
    notifyListeners();
  }

  void clearMask() {
    _masks.clear();
    _maskIdCounter = 0;
    _maskedImageBytes = null;
    notifyListeners();
  }

  void clearSelectedImage() {
    _selectedImage = null;
    _originalImage = null;
    _processedImage = null;
    _masks.clear();
    _maskIdCounter = 0;
    _maskedImageBytes = null;
    _historyStack.clear();
    _historyIndex = -1;
    _loadedEditState = null; // Clear loaded EXIF state
    _isResizing = false;
    notifyListeners();
  }

  /// Reset the image back to the original unwatermarked image
  /// This clears all edits, masks, and history, restoring to the initial state
  Future<void> resetToOriginalImage() async {
    if (_originalImage == null) {
      // No original image to reset to
      return;
    }

    // Set image immediately with original
    _selectedImage = _originalImage;
    
    // Clear all processed state
    _processedImage = null;
    _masks.clear();
    _maskIdCounter = 0;
    _maskedImageBytes = null;
    _historyStack.clear();
    _historyIndex = -1;
    
    // Notify listeners immediately
    notifyListeners();

    // Resize to 1080p max if needed (runs in isolate, non-blocking)
    _isResizing = true;
    notifyListeners();
    
    try {
      final resizedPath = await compute(resizeImageTo1080pIsolate, _originalImage!.path);
      if (resizedPath != null) {
        final resizedFile = File(resizedPath);
        if (await resizedFile.exists()) {
          _selectedImage = resizedFile;
          notifyListeners();
        }
      }
    } catch (e) {
      print('[ImageState] Error resizing image in resetToOriginalImage: $e');
    } finally {
      _isResizing = false;
      notifyListeners();
    }
    
    // Reload EXIF state from original image
    _loadExifState(_originalImage!);
  }

  /// Watermarks an image file and returns the watermarked file
  /// This is called when saving to gallery
  /// Returns null if watermarking fails
  Future<File?> watermarkImage(File imageFile) async {
    try {
      await _watermarkService.readImg(filename: imageFile.path);
      _watermarkService.readWm(_defaultWatermarkText, mode: 'str');
      
      // Create watermarked image
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final watermarkedPath = '${tempDir.path}/watermarked_$timestamp.png';
      
      await _watermarkService.embed(filename: watermarkedPath);
      
      final watermarkedFile = File(watermarkedPath);
      if (await watermarkedFile.exists()) {
        return watermarkedFile;
      }
      return null;
    } catch (e) {
      print('[ImageState] Watermarking failed: $e');
      return null;
    }
  }

  /// Applies blind watermark to image bytes and returns watermarked bytes
  /// This is called when saving the image, not when uploading
  Future<Uint8List> applyWatermarkToBytes(Uint8List imageBytes) async {
    try {
      // Decode the image
      final image = img.decodeImage(imageBytes);
      if (image == null) {
        throw Exception('Failed to decode image');
      }

      // Initialize watermark service with image and watermark text
      await _watermarkService.readImg(image: image);
      _watermarkService.readWm(_defaultWatermarkText, mode: 'str');

      // Embed watermark
      final watermarkedImage = await _watermarkService.embed();

      // Encode back to bytes (use PNG to preserve quality)
      return Uint8List.fromList(img.encodePng(watermarkedImage));
    } catch (e) {
      print('[ImageState] Error applying watermark: $e');
      // If watermarking fails, return original bytes
      return imageBytes;
    }
  }
}
