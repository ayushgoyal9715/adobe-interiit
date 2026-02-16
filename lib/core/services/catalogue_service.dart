// Service for calling Catalogue (Virtual Try-On) API

import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../config/app_config.dart';

class CatalogueService {
  static final CatalogueService _instance = CatalogueService._internal();
  factory CatalogueService() => _instance;
  CatalogueService._internal();

  /// Generate catalogue try-on image
  /// 
  /// [prompt] - Text prompt describing the desired output (required)
  /// [modelImage] - Spatial/model image (person image) - optional
  /// [garmentImage] - Garment/subject image (clothing item) - optional
  /// [height] - Output height (default: 512, must be multiple of 16)
  /// [width] - Output width (default: 384, must be multiple of 16)
  /// [seed] - Random seed for reproducibility (default: 0)
  /// [guidanceScale] - Guidance scale for generation (default: 3.5)
  /// [numInferenceSteps] - Number of inference steps (default: 30)
  /// [showType] - Output type: "follow spatial image", "follow height & width", or "all outputs" (default: "follow spatial image")
  /// 
  /// Returns the generated image as a File
  Future<File> generateCatalogue({
    required String prompt,
    File? modelImage,
    File? garmentImage,
    int height = 512,
    int width = 384,
    int seed = 0,
    double guidanceScale = 3.5,
    int numInferenceSteps = 30,
    String showType = "follow spatial image",
  }) async {
    print('[Catalogue] generateCatalogue called with prompt: "$prompt"');
    print('[Catalogue] Model image: ${modelImage != null}, Garment image: ${garmentImage != null}');

    try {
      // Validate prompt is not empty
      if (prompt.trim().isEmpty) {
        throw Exception('Prompt cannot be empty');
      }

      // Validate show_type
      if (!["follow spatial image", "follow height & width", "all outputs"].contains(showType)) {
        throw Exception('show_type must be one of: "follow spatial image", "follow height & width", "all outputs"');
      }

      // Ensure dimensions are multiples of 16
      final adjustedHeight = height - (height % 16);
      final adjustedWidth = width - (width % 16);

      // Build the API endpoint URL
      final apiBaseUrl = await AppConfig.apiBaseUrl;
      final url = Uri.parse('$apiBaseUrl/catalogue/generate');

      // Create multipart request
      final request = http.MultipartRequest('POST', url);

      // Add prompt (required)
      request.fields['prompt'] = prompt;

      // Add model image if provided
      if (modelImage != null) {
        if (!await modelImage.exists()) {
          throw Exception('Model image file does not exist');
        }
        final modelImageBytes = await modelImage.readAsBytes();
        final modelImageStream = http.ByteStream.fromBytes(modelImageBytes);
        final modelImageMultipartFile = http.MultipartFile(
          'model_image',
          modelImageStream,
          modelImageBytes.length,
          filename: modelImage.path.split('/').last,
          contentType: MediaType('image', 'png'),
        );
        request.files.add(modelImageMultipartFile);
      }

      // Add garment image if provided
      if (garmentImage != null) {
        if (!await garmentImage.exists()) {
          throw Exception('Garment image file does not exist');
        }
        final garmentImageBytes = await garmentImage.readAsBytes();
        final garmentImageStream = http.ByteStream.fromBytes(garmentImageBytes);
        final garmentImageMultipartFile = http.MultipartFile(
          'garment_image',
          garmentImageStream,
          garmentImageBytes.length,
          filename: garmentImage.path.split('/').last,
          contentType: MediaType('image', 'png'),
        );
        request.files.add(garmentImageMultipartFile);
      }

      // Add other parameters
      request.fields['height'] = adjustedHeight.toString();
      request.fields['width'] = adjustedWidth.toString();
      request.fields['seed'] = seed.toString();
      request.fields['guidance_scale'] = guidanceScale.toString();
      request.fields['num_inference_steps'] = numInferenceSteps.toString();
      request.fields['show_type'] = showType;

      print('[Catalogue] Sending request to $url');
      print('[Catalogue] Parameters: height=$adjustedHeight, width=$adjustedWidth, seed=$seed, guidance_scale=$guidanceScale, num_inference_steps=$numInferenceSteps, show_type=$showType');

      // Send request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      print('[Catalogue] Response status: ${response.statusCode}');

      // Handle response
      if (response.statusCode == 200) {
        // Success - save response as image file
        final imageBytes = response.bodyBytes;
        
        // Create temporary file for the result
        final tempDir = Directory.systemTemp;
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final resultFile = File('${tempDir.path}/catalogue_result_$timestamp.png');
        await resultFile.writeAsBytes(imageBytes);
        
        print('[Catalogue] Image generated successfully, saved to ${resultFile.path}');
        
        return resultFile;
      } else {
        // Error response
        String errorMessage = 'API request failed';
        try {
          // Try to parse error JSON
          final errorBody = response.body;
          if (errorBody.isNotEmpty) {
            errorMessage = 'API error: $errorBody';
          }
        } catch (e) {
          errorMessage = 'API request failed with status ${response.statusCode}';
        }
        print('[Catalogue] Error: $errorMessage');
        throw Exception(errorMessage);
      }
    } catch (e, stackTrace) {
      print('[Catalogue] ERROR during API call: $e');
      print('[Catalogue] Stack trace: $stackTrace');
      
      // Re-throw with more context if it's not already an Exception
      if (e is Exception) {
        rethrow;
      } else {
        throw Exception('Failed to generate catalogue: $e');
      }
    }
  }
}





