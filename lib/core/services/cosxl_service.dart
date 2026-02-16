// Service for calling CosXL Edit API for scene transfer

import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image/image.dart' as img;
import '../config/app_config.dart';
import '../utils/image_utils.dart';
import '../utils/mask_utils.dart';

class CosXLService {
  static final CosXLService _instance = CosXLService._internal();
  factory CosXLService() => _instance;
  CosXLService._internal();

  /// Resizes and compresses an image file if needed before sending to API.
  /// Reduces image size to prevent server overload.
  /// Returns a temp file with the processed image.
  Future<File> _prepareImageForApi(File imageFile) async {
    try {
      // Decode the image
      final decodedImage = await decodeImageFile(imageFile);
      if (decodedImage == null) {
        throw Exception('Failed to decode image for API preparation');
      }

      // Much more aggressive limits for nginx compatibility
      // Most nginx servers have 1-2MB default limits
      const maxDimension = 768; // Reduced from 1024px
      const maxFileSizeMB = 1.5; // Reduced from 5MB - safer for nginx
      const targetFileSizeMB = 1.0; // Target size to aim for

      int currentWidth = decodedImage.width;
      int currentHeight = decodedImage.height;
      img.Image processedImage = decodedImage;
      bool wasResized = false;

      // First, resize if needed based on dimensions
      if (currentWidth > maxDimension || currentHeight > maxDimension) {
        final scale = maxDimension /
            (currentWidth > currentHeight ? currentWidth : currentHeight);
        final newWidth = (currentWidth * scale).round();
        final newHeight = (currentHeight * scale).round();

        print(
          '[CosXL] Resizing image from ${currentWidth}x$currentHeight to ${newWidth}x$newHeight '
          'for API compatibility',
        );

        processedImage = img.copyResize(
          processedImage,
          width: newWidth,
          height: newHeight,
          interpolation: img.Interpolation.linear,
        );
        wasResized = true;
        currentWidth = newWidth;
        currentHeight = newHeight;
      }

      // Always use JPEG for compression (much smaller than PNG)
      // Start with reasonable quality and reduce if needed
      int quality = 85;
      var imageBytes = img.encodeJpg(processedImage, quality: quality);
      double fileSizeMB = imageBytes.length / (1024 * 1024);

      print(
        '[CosXL] Initial JPEG size: ${fileSizeMB.toStringAsFixed(2)}MB (quality: $quality)',
      );

      // Aggressively compress to meet size limits
      int resizeIterations = 0;
      const maxResizeIterations = 5;

      while (fileSizeMB > maxFileSizeMB && resizeIterations < maxResizeIterations) {
        // First try reducing quality
        while (fileSizeMB > targetFileSizeMB && quality >= 40) {
          quality -= 5;
          imageBytes = img.encodeJpg(processedImage, quality: quality);
          fileSizeMB = imageBytes.length / (1024 * 1024);
          print(
            '[CosXL] Reduced quality to $quality, size: ${fileSizeMB.toStringAsFixed(2)}MB',
          );
        }

        // If still too large after quality reduction, resize further
        if (fileSizeMB > maxFileSizeMB) {
          resizeIterations++;
          final scaleFactor = 0.75; // Reduce by 25% each time
          currentWidth = (currentWidth * scaleFactor).round();
          currentHeight = (currentHeight * scaleFactor).round();
          
          // Ensure minimum size
          if (currentWidth < 256) currentWidth = 256;
          if (currentHeight < 256) currentHeight = 256;

          print(
            '[CosXL] Resizing further to ${currentWidth}x$currentHeight (iteration $resizeIterations)',
          );

          processedImage = img.copyResize(
            processedImage,
            width: currentWidth,
            height: currentHeight,
            interpolation: img.Interpolation.linear,
          );

          // Reset quality and try again
          quality = 75;
          imageBytes = img.encodeJpg(processedImage, quality: quality);
          fileSizeMB = imageBytes.length / (1024 * 1024);
        }
      }

      // Final check - if still too large, use minimum quality
      if (fileSizeMB > maxFileSizeMB) {
        print(
          '[CosXL] WARNING: Image still too large (${fileSizeMB.toStringAsFixed(2)}MB) after compression. '
          'Using minimum quality...',
        );
        quality = 40;
        imageBytes = img.encodeJpg(processedImage, quality: quality);
        fileSizeMB = imageBytes.length / (1024 * 1024);
      }

      print(
        '[CosXL] Final image size: ${fileSizeMB.toStringAsFixed(2)}MB '
        '(${processedImage.width}x${processedImage.height}, quality: $quality)',
      );

      // Save as JPEG file
      final tempDir = Directory.systemTemp;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final processedFile = File(
        '${tempDir.path}/cosxl_prepared_${wasResized ? "resized" : "original"}_$timestamp.jpg',
      );
      await processedFile.writeAsBytes(imageBytes);

      return processedFile;
    } catch (e) {
      print('[CosXL] Error preparing image for API: $e');
      // Return original file if processing fails
      return imageFile;
    }
  }

  /// Cleans up temporary files safely
  Future<void> _cleanupTempFiles(List<File?> files) async {
    for (final file in files) {
      if (file != null) {
        try {
          if (await file.exists()) {
            await file.delete();
          }
        } catch (e) {
          print('[CosXL] Error deleting temp file ${file.path}: $e');
        }
      }
    }
  }

  /// Converts a boolean mask to a grayscale PNG image file.
  /// White (255) = masked area, Black (0) = unmasked area.
  Future<File> _maskToImageFile(
    List<List<bool>> mask,
    int imageWidth,
    int imageHeight,
  ) async {
    final maskImage = img.Image(width: imageWidth, height: imageHeight);

    for (int y = 0; y < imageHeight; y++) {
      for (int x = 0; x < imageWidth; x++) {
        if (y < mask.length && x < mask[y].length && mask[y][x]) {
          // Masked area: white
          maskImage.setPixel(x, y, img.ColorRgb8(255, 255, 255));
        } else {
          // Unmasked area: black
          maskImage.setPixel(x, y, img.ColorRgb8(0, 0, 0));
        }
      }
    }

    final maskBytes = img.encodePng(maskImage);
    final tempDir = Directory.systemTemp;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final maskFile = File('${tempDir.path}/mask_$timestamp.png');
    await maskFile.writeAsBytes(maskBytes);

    return maskFile;
  }

  /// Transfers scene of an image using CosXL API.
  ///
  /// [imageFile] - The image file to edit
  /// [prompt] - Edit instructions (e.g., "make it a cloudy day")
  /// [mask] - Optional boolean mask. If provided, only the mask image is sent to API
  /// [negativePrompt] - Things to avoid in the edited image (optional)
  /// [guidanceScale] - Guidance scale for generation (optional, default: 7.0)
  /// [steps] - Number of inference steps, 10-50 (optional, default: 20)
  ///
  /// Returns the edited image as a File
  Future<File> transferScene(
    File imageFile,
    String prompt, {
    List<List<bool>>? mask,
    String? negativePrompt,
    double? guidanceScale,
    int? steps,
  }) async {
    final totalTimer = Stopwatch()..start();
    print('[CosXL] transferScene called with prompt: "$prompt"');
    print('[CosXL] Mask provided: ${mask != null}');

    File? maskFile;
    File? preparedImageFile;
    File? fileToSend;
    try {
      // Validate image file exists
      if (!await imageFile.exists()) {
        throw Exception('Image file does not exist');
      }

      // Validate prompt is not empty
      if (prompt.trim().isEmpty) {
        throw Exception('Prompt cannot be empty');
      }

      // Prepare the image for API (resize/compress if needed)
      print('[CosXL] Preparing image for API upload...');
      final originalImage = await decodeImageFile(imageFile);
      if (originalImage == null) {
        throw Exception('Failed to decode image');
      }

      // Prepare the original image first
      final preparedOriginalFile = await _prepareImageForApi(imageFile);

      // If mask is provided, convert it to image file and use that instead
      if (mask != null) {
        // Get dimensions from prepared (possibly resized) image
        final preparedImage = await decodeImageFile(preparedOriginalFile);
        if (preparedImage == null) {
          throw Exception('Failed to decode prepared image');
        }

        final imageWidth = preparedImage.width;
        final imageHeight = preparedImage.height;

        // Resize mask to match prepared image dimensions
        List<List<bool>> processedMask = mask;
        final originalDims = (originalImage.width, originalImage.height);
        if (mask.length != originalDims.$2 ||
            (mask.isNotEmpty && mask[0].length != originalDims.$1)) {
          print(
            '[CosXL] Resizing mask from ${mask.length}x${mask.isNotEmpty ? mask[0].length : 0} '
            'to ${originalDims.$2}x${originalDims.$1}',
          );
          processedMask = resizeMask(
            mask,
            mask.length,
            mask.isNotEmpty ? mask[0].length : 0,
            originalDims.$2,
            originalDims.$1,
          );
        }

        // If image was resized, resize mask accordingly
        if (imageWidth != originalImage.width || imageHeight != originalImage.height) {
          final scaleX = imageWidth / originalImage.width;
          final scaleY = imageHeight / originalImage.height;
          final newMaskHeight = (processedMask.length * scaleY).round();
          final newMaskWidth = processedMask.isNotEmpty
              ? (processedMask[0].length * scaleX).round()
              : 0;

          print(
            '[CosXL] Resizing mask to match prepared image: ${newMaskHeight}x$newMaskWidth',
          );
          processedMask = resizeMask(
            processedMask,
            processedMask.length,
            processedMask.isNotEmpty ? processedMask[0].length : 0,
            newMaskHeight,
            newMaskWidth,
          );
        }

        // Convert mask to image file
        maskFile = await _maskToImageFile(
          processedMask,
          imageWidth,
          imageHeight,
        );
        
        // Prepare mask image for API (in case it's large)
        fileToSend = await _prepareImageForApi(maskFile);
        print('[CosXL] Using mask image instead of original image');
      } else {
        // Use prepared original image
        fileToSend = preparedOriginalFile;
        preparedImageFile = preparedOriginalFile;
      }

      // Build the API endpoint URL
      final apiBaseUrl = await AppConfig.apiBaseUrl;
      final url = Uri.parse('$apiBaseUrl/cosxl_edit');

      // Create multipart request
      final request = http.MultipartRequest('POST', url);

      // Add image file (either original or mask)
      final imageBytes = await fileToSend.readAsBytes();
      final imageSizeMB = imageBytes.length / (1024 * 1024);
      print(
        '[CosXL] Uploading image: ${imageSizeMB.toStringAsFixed(2)}MB '
        '(${fileToSend.path.split('/').last})',
      );
      
      final imageStream = http.ByteStream.fromBytes(imageBytes);
      final imageLength = imageBytes.length;
      
      // Determine content type based on file extension
      final fileExtension = fileToSend.path.split('.').last.toLowerCase();
      final contentType = fileExtension == 'jpg' || fileExtension == 'jpeg'
          ? MediaType('image', 'jpeg')
          : MediaType('image', 'png');
      
      final imageMultipartFile = http.MultipartFile(
        'image',
        imageStream,
        imageLength,
        filename: fileToSend.path.split('/').last,
        contentType: contentType,
      );
      request.files.add(imageMultipartFile);

      // Add prompt (required)
      request.fields['prompt'] = prompt;

      // Add optional parameters
      if (negativePrompt != null && negativePrompt.isNotEmpty) {
        request.fields['negative_prompt'] = negativePrompt;
      }
      if (guidanceScale != null) {
        request.fields['guidance_scale'] = guidanceScale.toString();
      }
      if (steps != null) {
        if (steps < 10 || steps > 50) {
          throw Exception('Steps must be between 10 and 50');
        }
        request.fields['steps'] = steps.toString();
      }

      print('[CosXL] Sending request to $url');
      print(
        '[CosXL] Parameters: prompt="$prompt", negative_prompt="${negativePrompt ?? ""}", guidance_scale=${guidanceScale ?? 7.0}, steps=${steps ?? 20}',
      );

      // Send request
      final apiTimer = Stopwatch()..start();
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      apiTimer.stop();
      print('[CosXL] TIMER: API call took ${apiTimer.elapsedMilliseconds}.${(apiTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

      print('[CosXL] Response status: ${response.statusCode}');

      // Handle response
      if (response.statusCode == 200) {
        // Success - validate and save response as image file
        final imageBytes = response.bodyBytes;

        // Validate that the response is actually a valid image
        if (imageBytes.isEmpty) {
          throw Exception('API returned empty response');
        }

        // Try to decode the image to ensure it's valid
        final decodedImage = img.decodeImage(imageBytes);
        if (decodedImage == null) {
          // Check if it might be a JSON error response
          try {
            final responseText = String.fromCharCodes(imageBytes);
            if (responseText.trim().startsWith('{') || responseText.trim().startsWith('[')) {
              throw Exception('API returned error: $responseText');
            }
          } catch (_) {
            // Not text, continue
          }
          throw Exception('API returned invalid image data. Response size: ${imageBytes.length} bytes');
        }

        // Determine file extension based on image format
        // Check for PNG signature (89 50 4E 47) or JPEG signature (FF D8 FF)
        String fileExtension = 'png';
        if (imageBytes.length >= 3 && 
            imageBytes[0] == 0xFF && 
            imageBytes[1] == 0xD8 && 
            imageBytes[2] == 0xFF) {
          fileExtension = 'jpg';
        } else if (imageBytes.length >= 4 &&
            imageBytes[0] == 0x89 &&
            imageBytes[1] == 0x50 &&
            imageBytes[2] == 0x4E &&
            imageBytes[3] == 0x47) {
          fileExtension = 'png';
        }

        // Create temporary file for the result
        final tempDir = Directory.systemTemp;
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final resultFile = File('${tempDir.path}/cosxl_result_$timestamp.$fileExtension');
        await resultFile.writeAsBytes(imageBytes);

        // Verify the saved file can be decoded
        final verifyImage = await decodeImageFile(resultFile);
        if (verifyImage == null) {
          throw Exception('Saved image file is corrupted or invalid');
        }

        print('[CosXL] Image edited successfully, saved to ${resultFile.path} (${decodedImage.width}x${decodedImage.height}, ${fileExtension.toUpperCase()})');

        // Clean up temporary files
        final filesToCleanup = <File?>[
          maskFile,
          preparedImageFile,
          if (fileToSend.path != imageFile.path) fileToSend,
        ];
        await _cleanupTempFiles(filesToCleanup);

        totalTimer.stop();
        print('[CosXL] TIMER: transferScene total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
        return resultFile;
      } else {
        // Error response
        String errorMessage = 'API request failed';
        try {
          final errorBody = response.body;
          
          // Check for 413 error specifically
          if (response.statusCode == 413 || errorBody.contains('413') || errorBody.contains('Request Entity Too Large')) {
            errorMessage = 'Image file is too large for the server.\n\n'
                'The image has been compressed, but it may still be too large.\n'
                'Please try with a smaller image or contact the server administrator.';
            
            // Log the actual file size for debugging
            final fileStat = await fileToSend.stat();
            final sizeMB = fileStat.size / (1024 * 1024);
            print('[CosXL] File size that caused 413 error: ${sizeMB.toStringAsFixed(2)}MB');
          } else if (errorBody.isNotEmpty) {
            errorMessage = 'API error: $errorBody';
          }
        } catch (e) {
          errorMessage =
              'API request failed with status ${response.statusCode}';
        }
        print('[CosXL] Error: $errorMessage');
        totalTimer.stop();
        print('[CosXL] TIMER: transferScene total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (error)');
        throw Exception(errorMessage);
      }
    } catch (e, stackTrace) {
      totalTimer.stop();
      print('[CosXL] TIMER: transferScene total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (exception)');
      print('[CosXL] ERROR during API call: $e');
      print('[CosXL] Stack trace: $stackTrace');

      // Clean up temporary files (fileToSend might be null if error occurred early)
      final filesToCleanup = <File?>[
        maskFile,
        preparedImageFile,
        if (fileToSend != null && fileToSend.path != imageFile.path) fileToSend,
      ];
      await _cleanupTempFiles(filesToCleanup);

      // Provide user-friendly error messages based on error type
      final baseUrl = await AppConfig.apiBaseUrl;
      String userFriendlyMessage;
      
      // Check for 413 error in exception message
      if (e.toString().contains('413') || e.toString().contains('Request Entity Too Large')) {
        userFriendlyMessage = 'Image file is too large for the server.\n\n'
            'The image has been automatically compressed, but it may still exceed server limits.\n'
            'Please try:\n'
            '1. Using a smaller or lower resolution image\n'
            '2. Contacting the server administrator to increase upload limits';
      } else if (e is SocketException || e.toString().contains('Failed host lookup') || e.toString().contains('Network is unreachable')) {
        userFriendlyMessage = 'Cannot connect to the CosXL API server.\n\n'
            'Please ensure:\n'
            '1. The CosXL server is running (check: $baseUrl/health)\n'
            '2. Your device/emulator can reach the server\n'
            '   - Android Emulator: Use 10.0.2.2 instead of localhost\n'
            '   - Physical Device: Use your computer\'s IP address\n'
            '3. Check your network connection\n\n'
            'Error: ${e.toString()}';
      } else if (e is http.ClientException || e.toString().contains('Connection refused')) {
        userFriendlyMessage = 'Connection refused by the CosXL API server.\n\n'
            'The server at $baseUrl may not be running.\n'
            'Please start the server and try again.\n\n'
            'Error: ${e.toString()}';
      } else if (e is Exception) {
        userFriendlyMessage = 'Failed to transfer scene: ${e.toString()}';
      } else {
        userFriendlyMessage = 'Failed to transfer scene: $e';
      }

      throw Exception(userFriendlyMessage);
    }
  }
}
