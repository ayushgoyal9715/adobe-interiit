// Service for calling Text Extractor API to extract captions from images

import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../config/app_config.dart';

class TextExtractorService {
  static final TextExtractorService _instance = TextExtractorService._internal();
  factory TextExtractorService() => _instance;
  TextExtractorService._internal();

  /// Extracts ambience/weather caption from a reference image.
  /// 
  /// [imageFile] - The reference image file to extract caption from
  /// 
  /// Returns the extracted caption/prompt string
  Future<String> extractAmbienceCaption(File imageFile) async {
    print('[TextExtractor] extractAmbienceCaption called for: ${imageFile.path}');

    try {
      // Validate image file exists
      if (!await imageFile.exists()) {
        throw Exception('Image file does not exist');
      }

      // Build the API endpoint URL
      final textExtractorApiBaseUrl = await AppConfig.textExtractorApiBaseUrl;
      final url = Uri.parse('$textExtractorApiBaseUrl/caption/ambience');

      // Create multipart request
      final request = http.MultipartRequest('POST', url);

      // Add image file
      final imageBytes = await imageFile.readAsBytes();
      final imageStream = http.ByteStream.fromBytes(imageBytes);
      final imageLength = imageBytes.length;
      final imageMultipartFile = http.MultipartFile(
        'image',
        imageStream,
        imageLength,
        filename: imageFile.path.split('/').last,
      );
      request.files.add(imageMultipartFile);

      print('[TextExtractor] Sending request to $url');

      // Send request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      print('[TextExtractor] Response status: ${response.statusCode}');

      // Handle response
      if (response.statusCode == 200) {
        // Parse JSON response
        final jsonResponse = json.decode(response.body);
        
        if (jsonResponse['success'] == true && jsonResponse['caption'] != null) {
          final caption = jsonResponse['caption'] as String;
          print('[TextExtractor] Extracted caption: "$caption"');
          return caption;
        } else {
          throw Exception('API returned success=false or missing caption');
        }
      } else {
        // Error response
        String errorMessage = 'API request failed';
        try {
          // Try to parse error JSON
          final errorBody = response.body;
          if (errorBody.isNotEmpty) {
            final errorJson = json.decode(errorBody);
            if (errorJson['detail'] != null) {
              errorMessage = 'API error: ${errorJson['detail']}';
            } else {
              errorMessage = 'API error: $errorBody';
            }
          }
        } catch (e) {
          errorMessage = 'API request failed with status ${response.statusCode}';
        }
        print('[TextExtractor] Error: $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e, stackTrace) {
      print('[TextExtractor] ERROR during API call: $e');
      print('[TextExtractor] Stack trace: $stackTrace');
      
      // Re-throw with more context if it's not already an Exception
      if (e is Exception) {
        rethrow;
      } else {
        throw Exception('Failed to extract ambience caption: $e');
      }
    }
  }
}

