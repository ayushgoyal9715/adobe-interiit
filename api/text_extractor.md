# Text Extractor API Documentation

## Overview

The Text Extractor API is a FastAPI-based service that uses Moondream2 (a Vision-Language Model) to extract captions and descriptions from images. The API provides endpoints for single image captioning, ambience/weather extraction, and batch processing.

**Base URL**: `http://localhost:8001`

## Starting the API Server

```bash
python3 text_extractor_api.py
```

The server will start on `http://0.0.0.0:8001` (accessible at `http://localhost:8001`).

## Test Script: `test_text_extractor_api.py`

The `test_text_extractor_api.py` script provides a comprehensive testing suite for the Text Extractor API. It includes functions to test all available endpoints and verify the API's functionality.

### Features

The test script includes three main test functions:

1. **`test_caption(image_path, question=None)`** - Tests the main caption endpoint
   - Extracts captions from images with optional custom questions
   - Uses the `/caption` endpoint

2. **`test_ambience_caption(image_path)`** - Tests the ambience/weather extraction endpoint
   - Specifically designed for extracting weather, ambience, lighting, and season descriptions
   - Uses the `/caption/ambience` endpoint with a predefined question

3. **`test_batch(image_paths, question=None)`** - Tests batch processing
   - Processes multiple images in a single request
   - Uses the `/caption/batch` endpoint

### Usage

#### Basic Usage

```bash
# Test with a single image (uses default question)
python3 test_text_extractor_api.py mountain.png

# Test with a custom question
python3 test_text_extractor_api.py photo.jpg "What is in this image?"

# Test with ambience-specific question
python3 test_text_extractor_api.py image.png "Describe the weather and season."
```

#### What the Test Script Does

1. **Health Check**: Verifies the API is running before running tests
2. **Default Caption Test**: Tests the `/caption` endpoint with the provided image
3. **Ambience Caption Test**: Tests the `/caption/ambience` endpoint
4. **Custom Question Tests**: If a question is provided, tests additional custom questions

#### Example Output

```
✓ API is running

============================================================
Testing caption extraction for: mountain.png
✓ Success!
Question: Describe this image in detail.
Caption: A snow-covered mountain peak with clear blue sky and scattered clouds.

============================================================
Testing ambience caption for: mountain.png
✓ Success!
Question: Describe the weather of the image in less than 70 words.
Caption: Clear, sunny day with a snow-covered mountain peak and scattered clouds.

============================================================
Testing caption extraction for: mountain.png
Question: What is the main subject of this image?
✓ Success!
Question: What is the main subject of this image?
Caption: The main subject is a snow-covered mountain peak.
```

### Test Functions Details

#### `test_caption(image_path, question=None)`

- **Parameters**:
  - `image_path` (str): Path to the image file
  - `question` (str, optional): Custom question about the image
- **Returns**: Extracted caption string or `None` on error
- **Endpoint**: `POST /caption`

#### `test_ambience_caption(image_path)`

- **Parameters**:
  - `image_path` (str): Path to the image file
- **Returns**: Extracted ambience caption string or `None` on error
- **Endpoint**: `POST /caption/ambience`
- **Note**: Uses a predefined question optimized for weather/ambience extraction

#### `test_batch(image_paths, question=None)`

- **Parameters**:
  - `image_paths` (list): List of image file paths
  - `question` (str, optional): Question to apply to all images
- **Returns**: Dictionary with batch results or `None` on error
- **Endpoint**: `POST /caption/batch`

## API Endpoints

### 1. Health Check

**GET** `/health`

Check if the API is running and the model is loaded.

**Response**:
```json
{
  "status": "healthy",
  "model_loaded": true
}
```

### 2. Root Endpoint

**GET** `/`

Get API information.

**Response**:
```json
{
  "status": "ok",
  "service": "Moondream2 Image Captioning API",
  "device": "cuda",
  "model": "vikhyatk/moondream2"
}
```

### 3. Caption Extraction

**POST** `/caption`

Extract caption/description from an image with optional custom question.

**Parameters**:
- `file` (File, required): Image file (JPEG, PNG, etc.)
- `question` (String, optional): Custom question about the image. Default: "Describe this image in detail."

**Response**:
```json
{
  "success": true,
  "caption": "A snow-covered mountain peak with clear blue sky...",
  "question": "Describe this image in detail."
}
```

### 4. Ambience Caption Extraction

**POST** `/caption/ambience`

Extract weather and ambience description from an image. Uses a predefined question optimized for weather/atmosphere.

**Parameters**:
- `file` (File, required): Image file

**Response**:
```json
{
  "success": true,
  "caption": "Clear, sunny day with a snow-covered mountain peak...",
  "question": "Describe the weather of the image in less than 70 words."
}
```

### 5. Batch Processing

**POST** `/caption/batch`

Extract captions from multiple images in a single request.

**Parameters**:
- `files` (List[File], required): List of image files
- `question` (String, optional): Question to apply to all images

**Response**:
```json
{
  "success": true,
  "results": [
    {
      "filename": "image1.png",
      "success": true,
      "caption": "Caption for image1..."
    },
    {
      "filename": "image2.png",
      "success": true,
      "caption": "Caption for image2..."
    }
  ],
  "question": "Describe this image in detail."
}
```

## Calling from Flutter

### Prerequisites

Add the `http` package to your `pubspec.yaml`:

```yaml
dependencies:
  http: ^1.1.0
  path: ^1.8.3
```

Then run:
```bash
flutter pub get
```

### Flutter Implementation

#### 1. Basic Caption Extraction

```dart
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';

Future<String> extractCaption(File imageFile, {String? question}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('http://localhost:8001/caption'),
  );
  
  // Add image file
  request.files.add(
    await http.MultipartFile.fromPath('file', imageFile.path),
  );
  
  // Add optional question
  if (question != null) {
    request.fields['question'] = question;
  }
  
  try {
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      var jsonResponse = json.decode(responseBody);
      if (jsonResponse['success'] == true) {
        return jsonResponse['caption'];
      } else {
        throw Exception('API returned success=false');
      }
    } else {
      throw Exception('HTTP ${response.statusCode}: $responseBody');
    }
  } catch (e) {
    throw Exception('Error calling API: $e');
  }
}
```

#### 2. Ambience Caption Extraction

```dart
Future<String> extractAmbienceCaption(File imageFile) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('http://localhost:8001/caption/ambience'),
  );
  
  request.files.add(
    await http.MultipartFile.fromPath('file', imageFile.path),
  );
  
  try {
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      var jsonResponse = json.decode(responseBody);
      if (jsonResponse['success'] == true) {
        return jsonResponse['caption'];
      } else {
        throw Exception('API returned success=false');
      }
    } else {
      throw Exception('HTTP ${response.statusCode}: $responseBody');
    }
  } catch (e) {
    throw Exception('Error calling API: $e');
  }
}
```

#### 3. Batch Processing

```dart
Future<Map<String, dynamic>> extractCaptionsBatch(
  List<File> imageFiles, {
  String? question,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('http://localhost:8001/caption/batch'),
  );
  
  // Add all image files
  for (var file in imageFiles) {
    request.files.add(
      await http.MultipartFile.fromPath('files', file.path),
    );
  }
  
  // Add optional question
  if (question != null) {
    request.fields['question'] = question;
  }
  
  try {
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      var jsonResponse = json.decode(responseBody);
      if (jsonResponse['success'] == true) {
        return jsonResponse;
      } else {
        throw Exception('API returned success=false');
      }
    } else {
      throw Exception('HTTP ${response.statusCode}: $responseBody');
    }
  } catch (e) {
    throw Exception('Error calling API: $e');
  }
}
```

#### 4. Complete Flutter Widget Example

```dart
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class TextExtractorWidget extends StatefulWidget {
  @override
  _TextExtractorWidgetState createState() => _TextExtractorWidgetState();
}

class _TextExtractorWidgetState extends State<TextExtractorWidget> {
  File? _selectedImage;
  String? _caption;
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        _selectedImage = File(image.path);
        _caption = null;
      });
    }
  }

  Future<void> _extractCaption() async {
    if (_selectedImage == null) return;
    
    setState(() {
      _isLoading = true;
      _caption = null;
    });

    try {
      // Extract ambience caption
      final caption = await extractAmbienceCaption(_selectedImage!);
      setState(() {
        _caption = caption;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _caption = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Text Extractor')),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ElevatedButton(
              onPressed: _pickImage,
              child: Text('Pick Image'),
            ),
            SizedBox(height: 16),
            if (_selectedImage != null) ...[
              Image.file(_selectedImage!, height: 200),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isLoading ? null : _extractCaption,
                child: _isLoading
                    ? CircularProgressIndicator()
                    : Text('Extract Ambience Caption'),
              ),
            ],
            if (_caption != null) ...[
              SizedBox(height: 16),
              Text(
                'Caption:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(_caption!),
            ],
          ],
        ),
      ),
    );
  }
}
```

#### 5. Health Check

```dart
Future<bool> checkApiHealth() async {
  try {
    final response = await http.get(
      Uri.parse('http://localhost:8001/health'),
    );
    
    if (response.statusCode == 200) {
      var jsonResponse = json.decode(response.body);
      return jsonResponse['status'] == 'healthy' && 
             jsonResponse['model_loaded'] == true;
    }
    return false;
  } catch (e) {
    return false;
  }
}
```

### Error Handling

The API returns appropriate HTTP status codes:
- `200`: Success
- `500`: Internal Server Error (model error, processing error, etc.)

Error responses include a JSON object:
```json
{
  "detail": "Error message here"
}
```

### Network Configuration

**Important**: When running the Flutter app on a physical device or emulator:

1. **For Android Emulator**: Use `http://10.0.2.2:8001` instead of `localhost:8001`
2. **For iOS Simulator**: Use `http://localhost:8001` (works as expected)
3. **For Physical Devices**: Use your computer's local IP address (e.g., `http://192.168.1.100:8001`)

To find your local IP:
- **Linux/Mac**: `ifconfig` or `ip addr show`
- **Windows**: `ipconfig`

Example for Android:
```dart
// Use this for Android emulator
final apiUrl = Platform.isAndroid 
    ? 'http://10.0.2.2:8001'
    : 'http://localhost:8001';
```

### Complete Flutter Service Class

```dart
import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/foundation.dart';

class TextExtractorService {
  final String baseUrl;
  
  TextExtractorService({String? baseUrl}) 
      : baseUrl = baseUrl ?? 'http://localhost:8001';

  Future<bool> checkHealth() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/health'));
      if (response.statusCode == 200) {
        final json = jsonDecode(response.body);
        return json['status'] == 'healthy' && json['model_loaded'] == true;
      }
      return false;
    } catch (e) {
      debugPrint('Health check failed: $e');
      return false;
    }
  }

  Future<String> extractCaption(File imageFile, {String? question}) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/caption'),
    );
    
    request.files.add(
      await http.MultipartFile.fromPath('file', imageFile.path),
    );
    
    if (question != null) {
      request.fields['question'] = question;
    }
    
    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      final json = jsonDecode(responseBody);
      if (json['success'] == true) {
        return json['caption'];
      }
      throw Exception('API error: ${json.toString()}');
    }
    throw Exception('HTTP ${response.statusCode}: $responseBody');
  }

  Future<String> extractAmbienceCaption(File imageFile) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/caption/ambience'),
    );
    
    request.files.add(
      await http.MultipartFile.fromPath('file', imageFile.path),
    );
    
    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      final json = jsonDecode(responseBody);
      if (json['success'] == true) {
        return json['caption'];
      }
      throw Exception('API error: ${json.toString()}');
    }
    throw Exception('HTTP ${response.statusCode}: $responseBody');
  }

  Future<Map<String, dynamic>> extractBatch(
    List<File> imageFiles, {
    String? question,
  }) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/caption/batch'),
    );
    
    for (var file in imageFiles) {
      request.files.add(
        await http.MultipartFile.fromPath('files', file.path),
      );
    }
    
    if (question != null) {
      request.fields['question'] = question;
    }
    
    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    
    if (response.statusCode == 200) {
      return jsonDecode(responseBody);
    }
    throw Exception('HTTP ${response.statusCode}: $responseBody');
  }
}
```

## Testing the API

### Using the Test Script

```bash
# Make sure the API is running first
python3 text_extractor_api.py

# In another terminal, run the test script
python3 test_text_extractor_api.py mountain.png
```

### Using cURL

```bash
# Health check
curl http://localhost:8001/health

# Extract caption
curl -X POST "http://localhost:8001/caption" \
  -F "file=@mountain.png" \
  -F "question=What is in this image?"

# Extract ambience caption
curl -X POST "http://localhost:8001/caption/ambience" \
  -F "file=@mountain.png"
```

### Using Python requests

```python
import requests

# Extract ambience caption
with open("mountain.png", "rb") as f:
    response = requests.post(
        "http://localhost:8001/caption/ambience",
        files={"file": f}
    )
    result = response.json()
    print(result["caption"])
```

## Notes

- The API uses CORS middleware, allowing requests from any origin
- The model is loaded once at startup and reused for all requests
- Supported image formats: JPEG, PNG, and other formats supported by PIL
- The API automatically converts images to RGB format
- For production use, consider adding authentication and rate limiting


