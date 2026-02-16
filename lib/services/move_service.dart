// Service for calling Move API endpoints

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../core/config/app_config.dart';
import '../core/utils/image_utils.dart';
import '../core/utils/mask_utils.dart';
import '../core/utils/base64_utils.dart';

class MoveService {
  static final MoveService _instance = MoveService._internal();
  factory MoveService() => _instance;
  MoveService._internal();

  /// Moves an object within an image using a single API call
  ///
  /// [imageFile] - The original image file
  /// [mask] - Boolean mask where true indicates the area to move (non-dilated)
  /// [startX] - Start X coordinate (center of mask/centroid)
  /// [startY] - Start Y coordinate (center of mask/centroid)
  /// [endX] - End X coordinate (destination point)
  /// [endY] - End Y coordinate (destination point)
  /// [useDepthAware] - Enable depth-aware scaling (default: true)
  /// [depthScaleFactor] - Optional manual scale factor override
  ///
  /// Returns the result image as a File
  Future<File> moveObject({
    required File imageFile,
    required List<List<bool>> mask,
    required int startX,
    required int startY,
    required int endX,
    required int endY,
    bool useDepthAware = true,
    double? depthScaleFactor,
  }) async {
    final totalTimer = Stopwatch()..start();
    print('[MoveService] Moving object...');
    print('[MoveService] From ($startX, $startY) to ($endX, $endY)');

    // Load and process image
    var decodedImage = await decodeImageFile(imageFile);
    if (decodedImage == null) {
      throw Exception('Failed to decode image');
    }

    final processedImage = _resizeImageIfNeeded(decodedImage);
    final processedWidth = processedImage.width;
    final processedHeight = processedImage.height;

    // Resize mask to match processed image if needed
    List<List<bool>> processedMask = mask;
    if (mask.length != processedHeight ||
        (mask.isNotEmpty && mask[0].length != processedWidth)) {
      processedMask = resizeMask(
        mask,
        mask.length,
        mask.isNotEmpty ? mask[0].length : 0,
        processedHeight,
        processedWidth,
      );
    }

    // Convert to base64
    final imageBase64 = compressImageToBase64(processedImage);
    final maskBase64 = maskToBase64(
      processedMask,
      processedWidth,
      processedHeight,
    );

    // Scale coordinates to match processed image dimensions
    final scaleX = processedWidth / decodedImage.width;
    final scaleY = processedHeight / decodedImage.height;
    final processedStartX = (startX * scaleX).round();
    final processedStartY = (startY * scaleY).round();
    final processedEndX = (endX * scaleX).round();
    final processedEndY = (endY * scaleY).round();

    // Create multipart request
    final moveApiBaseUrl = await AppConfig.moveApiBaseUrl;
    final url = Uri.parse('$moveApiBaseUrl/move');
    final request = http.MultipartRequest('POST', url);

    // Add required fields
    request.fields['image_base64'] = imageBase64;
    request.fields['mask_base64'] = maskBase64;
    request.fields['start_x'] = processedStartX.toString();
    request.fields['start_y'] = processedStartY.toString();
    request.fields['end_x'] = processedEndX.toString();
    request.fields['end_y'] = processedEndY.toString();
    request.fields['use_depth_aware'] = useDepthAware.toString();

    // Add optional depth scale factor if provided
    if (depthScaleFactor != null) {
      request.fields['depth_scale_factor'] = depthScaleFactor.toString();
    }

    print('[MoveService] Sending request to $url');

    // Send request
    try {
      final apiTimer = Stopwatch()..start();
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      apiTimer.stop();
      print('[MoveService] TIMER: API call took ${apiTimer.elapsedMilliseconds}.${(apiTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');

      if (response.statusCode != 200) {
        throw Exception(
          'API request failed with status ${response.statusCode}: ${response.body}',
        );
      }

      // Parse response
      final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;

      if (jsonResponse['success'] != true) {
        throw Exception(
          jsonResponse['error'] as String? ??
              jsonResponse['message'] as String? ??
              'API request failed',
        );
      }

      final data = jsonResponse['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw Exception('API response missing data field');
      }

      final outputImageBase64 = data['output_image_base64'] as String?;
      if (outputImageBase64 == null) {
        throw Exception('API response missing output_image_base64');
      }

      print('[MoveService] Move completed successfully!');
      totalTimer.stop();
      print('[MoveService] TIMER: moveObject total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms');
      return _base64ToFile(outputImageBase64);
    } on FormatException catch (e) {
      totalTimer.stop();
      print('[MoveService] TIMER: moveObject total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (error)');
      throw Exception('Failed to parse API response: $e');
    } on http.ClientException catch (e) {
      totalTimer.stop();
      print('[MoveService] TIMER: moveObject total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (error)');
      throw Exception('Network error: ${e.message}');
    } catch (e) {
      totalTimer.stop();
      print('[MoveService] TIMER: moveObject total took ${totalTimer.elapsedMilliseconds}.${(totalTimer.elapsedMicroseconds % 1000).toString().padLeft(3, '0')}ms (error)');
      if (e is Exception) rethrow;
      throw Exception('Unexpected error: $e');
    }
  }

  /// Resize image if it's too large (to avoid API size limits)
  /// Note: Images are already resized to 1080p max (1920px) in ImageState,
  /// so this will typically not resize further unless image exceeds 2048px
  img.Image _resizeImageIfNeeded(img.Image image) {
    const maxDimension = 2048;
    if (image.width <= maxDimension && image.height <= maxDimension) {
      return image;
    }

    final scale =
        maxDimension /
        (image.width > image.height ? image.width : image.height);
    final newWidth = (image.width * scale).round();
    final newHeight = (image.height * scale).round();

    print(
      '[MoveService] Resizing image from ${image.width}x${image.height} to ${newWidth}x${newHeight}',
    );
    return img.copyResize(
      image,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.linear,
    );
  }


  /// Converts a base64 encoded string to a File
  File _base64ToFile(String base64String) {
    final imageBytes = base64Decode(base64String);
    final tempDir = Directory.systemTemp;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final resultFile = File('${tempDir.path}/move_result_$timestamp.png');
    resultFile.writeAsBytesSync(imageBytes);
    print('[MoveService] Result saved to ${resultFile.path}');
    return resultFile;
  }
}
