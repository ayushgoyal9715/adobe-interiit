# Remove and Move Features API - Flutter Integration Guide

## Table of Contents

1. [Overview](#overview)
2. [Base URL & Setup](#base-url--setup)
3. [Authentication](#authentication)
4. [API Endpoints](#api-endpoints)
   - [Remove Endpoints](#remove-endpoints)
   - [Move Endpoints](#move-endpoints)
5. [Flutter Implementation](#flutter-implementation)
6. [Complete Workflow Examples](#complete-workflow-examples)
7. [Error Handling](#error-handling)
8. [Best Practices](#best-practices)

---

## Overview

This API provides endpoints for object removal and movement in images. It uses session-based state management for multi-step workflows and supports both file uploads and base64 encoded images.

**Key Features:**
- Find objects in images using AI (DINO + SAM)
- Remove objects with multiple methods (by ID, by points, direct mask)
- Move objects with depth-aware scaling
- Session-based state management
- Support for both multipart file uploads and base64 strings

---

## Base URL & Setup

**Base URL:** `http://localhost:3000`

**API Base Path:** `/api/v1`

**Full Base URL:** `http://localhost:3000/api/v1`

### Starting the Server

```bash
# From project root
python run_server.py

# Or using uvicorn directly
uvicorn server.main:app --host localhost --port 3000 --reload
```

The API will be available at:
- **API**: http://localhost:3000
- **Interactive Docs**: http://localhost:3000/docs
- **OpenAPI Schema**: http://localhost:3000/openapi.json

---

## Authentication

Currently, the API does not require authentication. All endpoints are publicly accessible.

---

## API Endpoints

### Common Response Format

All endpoints return a standard response format:

```json
{
  "success": true,
  "message": "Operation completed successfully",
  "data": { ... },
  "error": null
}
```

**Error Response:**
```json
{
  "success": false,
  "message": "Error description",
  "error": "Detailed error message",
  "data": null
}
```

---

## Remove Endpoints

### 1. Find Objects

**Endpoint:** `POST /api/v1/remove/find-objects`

**Description:** Finds objects in an image using AI detection (DINO + SAM).

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `image` | File | No* | Image file (multipart/form-data) |
| `image_base64` | String | No* | Base64 encoded image string |
| `object_label` | String | No | Object label to search for (e.g., "person", "car") |
| `session_id` | String | No | Session ID for state management (optional) |

*Either `image` or `image_base64` must be provided.

**Response:**

```json
{
  "success": true,
  "message": "I found 2 objects. Please choose the number(s) you want to remove...",
  "data": {
    "objects": [
      {
        "id": 1,
        "label": "person",
        "box": [100.5, 200.3, 350.2, 600.8]
      },
      {
        "id": 2,
        "label": "dog",
        "box": [400.1, 150.5, 550.9, 400.2]
      }
    ],
    "preview_image_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "session_id": "550e8400-e29b-41d4-a716-446655440000"
  }
}
```

**Flutter Example:**

```dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class RemoveAPI {
  final String baseUrl = 'http://localhost:3000/api/v1/remove';
  
  Future<FindObjectsResponse> findObjects({
    File? imageFile,
    String? imageBase64,
    String? objectLabel,
    String? sessionId,
  }) async {
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/find-objects'));
    
    // Add image (either file or base64)
    if (imageFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath('image', imageFile.path),
      );
    } else if (imageBase64 != null) {
      request.fields['image_base64'] = imageBase64;
    } else {
      throw Exception('Either imageFile or imageBase64 must be provided');
    }
    
    // Add optional parameters
    if (objectLabel != null) {
      request.fields['object_label'] = objectLabel;
    }
    if (sessionId != null) {
      request.fields['session_id'] = sessionId;
    }
    
    var response = await request.send();
    var responseBody = await response.stream.bytesToString();
    var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
    
    if (jsonResponse['success'] == true) {
      return FindObjectsResponse.fromJson(jsonResponse);
    } else {
      throw Exception(jsonResponse['error'] ?? 'Failed to find objects');
    }
  }
}

// Response Models
class ObjectInfo {
  final int id;
  final String label;
  final List<double> box; // [x1, y1, x2, y2]
  
  ObjectInfo({required this.id, required this.label, required this.box});
  
  factory ObjectInfo.fromJson(Map<String, dynamic> json) {
    return ObjectInfo(
      id: json['id'] as int,
      label: json['label'] as String,
      box: List<double>.from(json['box'] as List),
    );
  }
}

class FindObjectsResponse {
  final bool success;
  final String? message;
  final String? error;
  final FindObjectsData? data;
  
  FindObjectsResponse({
    required this.success,
    this.message,
    this.error,
    this.data,
  });
  
  factory FindObjectsResponse.fromJson(Map<String, dynamic> json) {
    return FindObjectsResponse(
      success: json['success'] as bool,
      message: json['message'] as String?,
      error: json['error'] as String?,
      data: json['data'] != null
          ? FindObjectsData.fromJson(json['data'] as Map<String, dynamic>)
          : null,
    );
  }
}

class FindObjectsData {
  final List<ObjectInfo> objects;
  final String? previewImageBase64;
  final String sessionId;
  
  FindObjectsData({
    required this.objects,
    this.previewImageBase64,
    required this.sessionId,
  });
  
  factory FindObjectsData.fromJson(Map<String, dynamic> json) {
    return FindObjectsData(
      objects: (json['objects'] as List)
          .map((obj) => ObjectInfo.fromJson(obj as Map<String, dynamic>))
          .toList(),
      previewImageBase64: json['preview_image_base64'] as String?,
      sessionId: json['session_id'] as String,
    );
  }
}
```

---

### 2. Remove by ID

**Endpoint:** `POST /api/v1/remove/by-id`

**Description:** Removes one or more objects by their IDs from a previous find operation.

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `object_ids` | String | Yes | Comma-separated object IDs (e.g., "1,2,3") |
| `image` | File | No | Image file (if not using session) |
| `image_base64` | String | No | Base64 encoded image (if not using session) |
| `session_id` | String | Yes | Session ID from find-objects |

**Response:**

```json
{
  "success": true,
  "message": "Object 1 removed successfully.",
  "data": {
    "output_image_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "output_image_path": "outputs/temp/xxx_inpainted_lama.png",
    "session_id": "550e8400-e29b-41d4-a716-446655440000"
  }
}
```

**Flutter Example:**

```dart
Future<RemoveResponse> removeById({
  required List<int> objectIds,
  required String sessionId,
  File? imageFile,
  String? imageBase64,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('$baseUrl/by-id'),
  );
  
  request.fields['object_ids'] = objectIds.join(',');
  request.fields['session_id'] = sessionId;
  
  if (imageFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );
  } else if (imageBase64 != null) {
    request.fields['image_base64'] = imageBase64;
  }
  
  var response = await request.send();
  var responseBody = await response.stream.bytesToString();
  var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
  
  if (jsonResponse['success'] == true) {
    return RemoveResponse.fromJson(jsonResponse);
  } else {
    throw Exception(jsonResponse['error'] ?? 'Failed to remove objects');
  }
}

class RemoveResponse {
  final bool success;
  final String? message;
  final String? error;
  final RemoveData? data;
  
  RemoveResponse({
    required this.success,
    this.message,
    this.error,
    this.data,
  });
  
  factory RemoveResponse.fromJson(Map<String, dynamic> json) {
    return RemoveResponse(
      success: json['success'] as bool,
      message: json['message'] as String?,
      error: json['error'] as String?,
      data: json['data'] != null
          ? RemoveData.fromJson(json['data'] as Map<String, dynamic>)
          : null,
    );
  }
}

class RemoveData {
  final String? outputImageBase64;
  final String? outputImagePath;
  final String sessionId;
  
  RemoveData({
    this.outputImageBase64,
    this.outputImagePath,
    required this.sessionId,
  });
  
  factory RemoveData.fromJson(Map<String, dynamic> json) {
    return RemoveData(
      outputImageBase64: json['output_image_base64'] as String?,
      outputImagePath: json['output_image_path'] as String?,
      sessionId: json['session_id'] as String,
    );
  }
}
```

---

### 3. Remove by Points

**Endpoint:** `POST /api/v1/remove/by-points`

**Description:** Removes an object selected by clicking points on the image using SAM (Segment Anything Model).

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `positive_points` | String | Yes | JSON array of `{x, y}` points (foreground) |
| `negative_points` | String | No | JSON array of `{x, y}` points (background) |
| `image` | File | No* | Image file |
| `image_base64` | String | No* | Base64 encoded image |
| `session_id` | String | No | Session ID (optional) |

**Positive Points Format:**
```json
[
  {"x": 100.5, "y": 200.3},
  {"x": 150.2, "y": 210.8}
]
```

**Response:** Same as Remove by ID

**Flutter Example:**

```dart
Future<RemoveResponse> removeByPoints({
  required List<Offset> positivePoints,
  List<Offset>? negativePoints,
  File? imageFile,
  String? imageBase64,
  String? sessionId,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('$baseUrl/by-points'),
  );
  
  // Convert points to JSON
  var posPointsJson = positivePoints
      .map((p) => {'x': p.dx, 'y': p.dy})
      .toList();
  request.fields['positive_points'] = jsonEncode(posPointsJson);
  
  if (negativePoints != null && negativePoints.isNotEmpty) {
    var negPointsJson = negativePoints
        .map((p) => {'x': p.dx, 'y': p.dy})
        .toList();
    request.fields['negative_points'] = jsonEncode(negPointsJson);
  }
  
  if (imageFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );
  } else if (imageBase64 != null) {
    request.fields['image_base64'] = imageBase64;
  }
  
  if (sessionId != null) {
    request.fields['session_id'] = sessionId;
  }
  
  var response = await request.send();
  var responseBody = await response.stream.bytesToString();
  var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
  
  if (jsonResponse['success'] == true) {
    return RemoveResponse.fromJson(jsonResponse);
  } else {
    throw Exception(jsonResponse['error'] ?? 'Failed to remove by points');
  }
}
```

---

### 4. Remove Direct

**Endpoint:** `POST /api/v1/remove/direct`

**Description:** Removes an object directly using a provided mask.

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `mask` | File | No* | Mask file (grayscale PNG) |
| `mask_base64` | String | No* | Base64 encoded mask |
| `image` | File | No* | Image file |
| `image_base64` | String | No* | Base64 encoded image |
| `session_id` | String | No | Session ID (optional) |

**Response:** Same as Remove by ID

**Flutter Example:**

```dart
Future<RemoveResponse> removeDirect({
  required File maskFile,
  File? imageFile,
  String? maskBase64,
  String? imageBase64,
  String? sessionId,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('$baseUrl/direct'),
  );
  
  // Add mask
  if (maskFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('mask', maskFile.path),
    );
  } else if (maskBase64 != null) {
    request.fields['mask_base64'] = maskBase64;
  }
  
  // Add image
  if (imageFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );
  } else if (imageBase64 != null) {
    request.fields['image_base64'] = imageBase64;
  }
  
  if (sessionId != null) {
    request.fields['session_id'] = sessionId;
  }
  
  var response = await request.send();
  var responseBody = await response.stream.bytesToString();
  var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
  
  if (jsonResponse['success'] == true) {
    return RemoveResponse.fromJson(jsonResponse);
  } else {
    throw Exception(jsonResponse['error'] ?? 'Failed to remove object');
  }
}
```

---

## Move Endpoints

### 1. Find Objects (Move)

**Endpoint:** `POST /api/v1/move/find-objects`

**Description:** Same as remove find-objects, but prepares for move operation.

**Request/Response:** Identical to `/api/v1/remove/find-objects`

---

### 2. Initialize Move

**Endpoint:** `POST /api/v1/move/initialize`

**Description:** Initializes a move operation by removing the object from its original location. Returns a background image and mask data for the move operation.

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `object_id` | Integer | No* | Object ID from find-objects |
| `mask` | File | No* | Mask file (if not using object_id) |
| `mask_base64` | String | No* | Base64 encoded mask |
| `image` | File | No* | Original image file |
| `image_base64` | String | No* | Base64 encoded original image |
| `session_id` | String | No | Session ID from find-objects (if using object_id) |

*Either provide `object_id` with `session_id` OR provide `mask` directly.

**Response:**

```json
{
  "success": true,
  "message": "Click on the image where the object currently is (start position)...",
  "data": {
    "background_image_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "preview_image_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "mask_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "session_id": "550e8400-e29b-41d4-a716-446655440000",
    "move_mask_data": {
      "background_image_path": "outputs/temp/xxx_inpainted_lama.png",
      "original_image_path": "outputs/temp/xxx.jpg"
    }
  }
}
```

**Flutter Example:**

```dart
Future<MoveInitResponse> initializeMove({
  int? objectId,
  File? maskFile,
  String? maskBase64,
  File? imageFile,
  String? imageBase64,
  String? sessionId,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('http://localhost:3000/api/v1/move/initialize'),
  );
  
  if (objectId != null) {
    request.fields['object_id'] = objectId.toString();
  }
  
  if (maskFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('mask', maskFile.path),
    );
  } else if (maskBase64 != null) {
    request.fields['mask_base64'] = maskBase64;
  }
  
  if (imageFile != null) {
    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );
  } else if (imageBase64 != null) {
    request.fields['image_base64'] = imageBase64;
  }
  
  if (sessionId != null) {
    request.fields['session_id'] = sessionId;
  }
  
  var response = await request.send();
  var responseBody = await response.stream.bytesToString();
  var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
  
  if (jsonResponse['success'] == true) {
    return MoveInitResponse.fromJson(jsonResponse);
  } else {
    throw Exception(jsonResponse['error'] ?? 'Failed to initialize move');
  }
}

class MoveInitResponse {
  final bool success;
  final String? message;
  final String? error;
  final MoveInitData? data;
  
  MoveInitResponse({
    required this.success,
    this.message,
    this.error,
    this.data,
  });
  
  factory MoveInitResponse.fromJson(Map<String, dynamic> json) {
    return MoveInitResponse(
      success: json['success'] as bool,
      message: json['message'] as String?,
      error: json['error'] as String?,
      data: json['data'] != null
          ? MoveInitData.fromJson(json['data'] as Map<String, dynamic>)
          : null,
    );
  }
}

class MoveInitData {
  final String? backgroundImageBase64;
  final String? previewImageBase64;
  final String? maskBase64;
  final String sessionId;
  final Map<String, dynamic>? moveMaskData;
  
  MoveInitData({
    this.backgroundImageBase64,
    this.previewImageBase64,
    this.maskBase64,
    required this.sessionId,
    this.moveMaskData,
  });
  
  factory MoveInitData.fromJson(Map<String, dynamic> json) {
    return MoveInitData(
      backgroundImageBase64: json['background_image_base64'] as String?,
      previewImageBase64: json['preview_image_base64'] as String?,
      maskBase64: json['mask_base64'] as String?,
      sessionId: json['session_id'] as String,
      moveMaskData: json['move_mask_data'] as Map<String, dynamic>?,
    );
  }
}
```

---

### 3. Execute Move

**Endpoint:** `POST /api/v1/move/execute`

**Description:** Executes the move operation with depth-aware scaling and blending.

**Request Parameters:**

| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `start_x` | Integer | Yes | Start X coordinate (pixels) |
| `start_y` | Integer | Yes | Start Y coordinate (pixels) |
| `end_x` | Integer | Yes | End X coordinate (pixels) |
| `end_y` | Integer | Yes | End Y coordinate (pixels) |
| `use_depth_aware` | Boolean | No | Enable depth-aware scaling (default: true) |
| `depth_scale_factor` | Float | No | Manual scale factor (0.8-1.2) |
| `blending_method` | String | No | "poisson", "guided_filter", "multiband", or "lama" (default: "poisson") |
| `session_id` | String | No* | Session ID from initialize (if using session) |
| OR provide files directly: |
| `background_image` | File | No* | Background image file |
| `background_image_base64` | String | No* | Base64 encoded background image |
| `original_image` | File | No* | Original image file |
| `original_image_base64` | String | No* | Base64 encoded original image |
| `mask` | File | No* | Mask file |
| `mask_base64` | String | No* | Base64 encoded mask |

*Either provide `session_id` OR provide `background_image`, `original_image`, and `mask`.

**Response:**

```json
{
  "success": true,
  "message": "Object moved successfully",
  "data": {
    "output_image_base64": "iVBORw0KGgoAAAANSUhEUgAA...",
    "output_image_path": "outputs/temp/xxx_moved.png",
    "offset_x": 150,
    "offset_y": 200,
    "scale_factor_applied": 1.15,
    "source_depth": 0.65,
    "target_depth": 0.58,
    "processing_time_ms": 1245,
    "session_id": "550e8400-e29b-41d4-a716-446655440000"
  }
}
```

**Flutter Example:**

```dart
Future<MoveExecuteResponse> executeMove({
  required int startX,
  required int startY,
  required int endX,
  required int endY,
  bool useDepthAware = true,
  double? depthScaleFactor,
  String blendingMethod = 'poisson',
  String? sessionId,
  // If not using session:
  File? backgroundImageFile,
  String? backgroundImageBase64,
  File? originalImageFile,
  String? originalImageBase64,
  File? maskFile,
  String? maskBase64,
}) async {
  var request = http.MultipartRequest(
    'POST',
    Uri.parse('http://localhost:3000/api/v1/move/execute'),
  );
  
  // Required coordinates
  request.fields['start_x'] = startX.toString();
  request.fields['start_y'] = startY.toString();
  request.fields['end_x'] = endX.toString();
  request.fields['end_y'] = endY.toString();
  
  // Optional parameters
  request.fields['use_depth_aware'] = useDepthAware.toString();
  request.fields['blending_method'] = blendingMethod;
  if (depthScaleFactor != null) {
    request.fields['depth_scale_factor'] = depthScaleFactor.toString();
  }
  
  // Either use session_id or provide files
  if (sessionId != null) {
    request.fields['session_id'] = sessionId;
  } else {
    // Add background image
    if (backgroundImageFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'background_image',
          backgroundImageFile.path,
        ),
      );
    } else if (backgroundImageBase64 != null) {
      request.fields['background_image_base64'] = backgroundImageBase64;
    }
    
    // Add original image
    if (originalImageFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'original_image',
          originalImageFile.path,
        ),
      );
    } else if (originalImageBase64 != null) {
      request.fields['original_image_base64'] = originalImageBase64;
    }
    
    // Add mask
    if (maskFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath('mask', maskFile.path),
      );
    } else if (maskBase64 != null) {
      request.fields['mask_base64'] = maskBase64;
    }
  }
  
  var response = await request.send();
  var responseBody = await response.stream.bytesToString();
  var jsonResponse = jsonDecode(responseBody) as Map<String, dynamic>;
  
  if (jsonResponse['success'] == true) {
    return MoveExecuteResponse.fromJson(jsonResponse);
  } else {
    throw Exception(jsonResponse['error'] ?? 'Failed to execute move');
  }
}

class MoveExecuteResponse {
  final bool success;
  final String? message;
  final String? error;
  final MoveExecuteData? data;
  
  MoveExecuteResponse({
    required this.success,
    this.message,
    this.error,
    this.data,
  });
  
  factory MoveExecuteResponse.fromJson(Map<String, dynamic> json) {
    return MoveExecuteResponse(
      success: json['success'] as bool,
      message: json['message'] as String?,
      error: json['error'] as String?,
      data: json['data'] != null
          ? MoveExecuteData.fromJson(json['data'] as Map<String, dynamic>)
          : null,
    );
  }
}

class MoveExecuteData {
  final String? outputImageBase64;
  final String? outputImagePath;
  final int offsetX;
  final int offsetY;
  final double? scaleFactorApplied;
  final double? sourceDepth;
  final double? targetDepth;
  final int processingTimeMs;
  final String sessionId;
  
  MoveExecuteData({
    this.outputImageBase64,
    this.outputImagePath,
    required this.offsetX,
    required this.offsetY,
    this.scaleFactorApplied,
    this.sourceDepth,
    this.targetDepth,
    required this.processingTimeMs,
    required this.sessionId,
  });
  
  factory MoveExecuteData.fromJson(Map<String, dynamic> json) {
    return MoveExecuteData(
      outputImageBase64: json['output_image_base64'] as String?,
      outputImagePath: json['output_image_path'] as String?,
      offsetX: json['offset_x'] as int,
      offsetY: json['offset_y'] as int,
      scaleFactorApplied: json['scale_factor_applied'] != null
          ? (json['scale_factor_applied'] as num).toDouble()
          : null,
      sourceDepth: json['source_depth'] != null
          ? (json['source_depth'] as num).toDouble()
          : null,
      targetDepth: json['target_depth'] != null
          ? (json['target_depth'] as num).toDouble()
          : null,
      processingTimeMs: json['processing_time_ms'] as int,
      sessionId: json['session_id'] as String,
    );
  }
}
```

---

## Complete Workflow Examples

### Workflow 1: Remove Object by Label

```dart
Future<void> removeObjectByLabel() async {
  final api = RemoveAPI();
  
  try {
    // Step 1: Pick image
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile == null) return;
    
    final imageFile = File(pickedFile.path);
    
    // Step 2: Convert image to base64 (optional, can use file directly)
    final imageBytes = await imageFile.readAsBytes();
    final imageBase64 = base64Encode(imageBytes);
    
    // Step 3: Find objects
    final findResponse = await api.findObjects(
      imageBase64: imageBase64,
      objectLabel: 'person',
    );
    
    if (findResponse.success && findResponse.data != null) {
      final objects = findResponse.data!.objects;
      final sessionId = findResponse.data!.sessionId;
      final previewBase64 = findResponse.data!.previewImageBase64;
      
      // Display preview image with objects
      // Show user the detected objects
      
      // Step 4: Remove selected object (e.g., object ID 1)
      final removeResponse = await api.removeById(
        objectIds: [1],
        sessionId: sessionId,
      );
      
      if (removeResponse.success && removeResponse.data != null) {
        final outputBase64 = removeResponse.data!.outputImageBase64;
        
        // Display result image
        final outputBytes = base64Decode(outputBase64!);
        // Use outputBytes to display image
      }
    }
  } catch (e) {
    print('Error: $e');
  }
}
```

### Workflow 2: Remove Object by Point Selection

```dart
Future<void> removeObjectByPoints() async {
  final api = RemoveAPI();
  
  try {
    // Step 1: Pick image
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile == null) return;
    
    final imageFile = File(pickedFile.path);
    final imageBytes = await imageFile.readAsBytes();
    final imageBase64 = base64Encode(imageBytes);
    
    // Step 2: User clicks points on image
    // These would come from your image widget tap handlers
    final positivePoints = [
      Offset(100, 200), // User clicked here
      Offset(150, 210), // User clicked here
    ];
    
    final negativePoints = [
      Offset(50, 50), // Background point (optional)
    ];
    
    // Step 3: Remove by points
    final removeResponse = await api.removeByPoints(
      positivePoints: positivePoints,
      negativePoints: negativePoints,
      imageBase64: imageBase64,
    );
    
    if (removeResponse.success && removeResponse.data != null) {
      final outputBase64 = removeResponse.data!.outputImageBase64;
      // Display result
    }
  } catch (e) {
    print('Error: $e');
  }
}
```

### Workflow 3: Move Object

```dart
Future<void> moveObject() async {
  final moveAPI = MoveAPI(); // Similar to RemoveAPI but for move endpoints
  
  try {
    // Step 1: Pick image
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile == null) return;
    
    final imageFile = File(pickedFile.path);
    final imageBytes = await imageFile.readAsBytes();
    final imageBase64 = base64Encode(imageBytes);
    
    // Step 2: Find objects
    final findResponse = await moveAPI.findObjects(
      imageBase64: imageBase64,
      objectLabel: 'person',
    );
    
    if (findResponse.success && findResponse.data != null) {
      final sessionId = findResponse.data!.sessionId;
      
      // Step 3: Initialize move (removes object from original location)
      final initResponse = await moveAPI.initializeMove(
        objectId: 1, // Selected object
        sessionId: sessionId,
      );
      
      if (initResponse.success && initResponse.data != null) {
        final backgroundBase64 = initResponse.data!.backgroundImageBase64;
        final previewBase64 = initResponse.data!.previewImageBase64;
        final moveSessionId = initResponse.data!.sessionId;
        
        // Display preview to user
        // User clicks start position, then end position
        
        // Step 4: Execute move
        final executeResponse = await moveAPI.executeMove(
          startX: 100, // User clicked here (start)
          startY: 200,
          endX: 300, // User clicked here (end)
          endY: 400,
          useDepthAware: true,
          blendingMethod: 'poisson',
          sessionId: moveSessionId,
        );
        
        if (executeResponse.success && executeResponse.data != null) {
          final outputBase64 = executeResponse.data!.outputImageBase64;
          final offsetX = executeResponse.data!.offsetX;
          final offsetY = executeResponse.data!.offsetY;
          
          print('Object moved by ($offsetX, $offsetY) pixels');
          // Display result image
        }
      }
    }
  } catch (e) {
    print('Error: $e');
  }
}
```

---

## Error Handling

### Common HTTP Status Codes

| Status Code | Meaning | Action |
|-------------|---------|--------|
| 200 | Success | Process response data |
| 400 | Bad Request | Check request parameters |
| 404 | Not Found | Verify endpoint URL |
| 500 | Internal Server Error | Retry or contact support |

### Error Response Format

```json
{
  "success": false,
  "message": "Failed to find objects",
  "error": "Image file not found: path/to/image.jpg",
  "data": null
}
```

### Flutter Error Handling

```dart
class APIException implements Exception {
  final String message;
  final String? error;
  
  APIException(this.message, [this.error]);
  
  @override
  String toString() => error ?? message;
}

Future<T> handleAPIRequest<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on http.ClientException catch (e) {
    throw APIException('Network error: ${e.message}');
  } on FormatException catch (e) {
    throw APIException('Invalid response format: ${e.message}');
  } on SocketException catch (e) {
    throw APIException('Connection failed: ${e.message}');
  } catch (e) {
    throw APIException('Unexpected error: $e');
  }
}

// Usage
try {
  final response = await handleAPIRequest(() => api.findObjects(...));
  // Process response
} on APIException catch (e) {
  // Show error to user
  print('API Error: ${e.message}');
}
```

---

## Best Practices

### 1. Image Handling

**Base64 vs File Upload:**
- Use **base64** for small images (< 1MB) or when working with image strings
- Use **file upload** for larger images to avoid memory issues
- Always compress images before sending if possible

**Base64 Encoding:**
```dart
// Encode image to base64
Future<String> encodeImageToBase64(File imageFile) async {
  final bytes = await imageFile.readAsBytes();
  return base64Encode(bytes);
}

// Decode base64 to image
Uint8List decodeBase64ToImage(String base64String) {
  return base64Decode(base64String);
}
```

### 2. Session Management

- **Always store session_id** after find-objects
- **Reuse session_id** for subsequent operations in the same workflow
- **Sessions expire after 1 hour** of inactivity
- **Create new session** if you get "Session not found" error

```dart
class SessionManager {
  String? _currentSessionId;
  
  void setSession(String sessionId) {
    _currentSessionId = sessionId;
  }
  
  String? getSession() => _currentSessionId;
  
  void clearSession() {
    _currentSessionId = null;
  }
}
```

### 3. Loading States

Always show loading indicators during API calls:

```dart
class RemoveFeatureWidget extends StatefulWidget {
  @override
  _RemoveFeatureWidgetState createState() => _RemoveFeatureWidgetState();
}

class _RemoveFeatureWidgetState extends State<RemoveFeatureWidget> {
  bool _isLoading = false;
  String? _errorMessage;
  
  Future<void> _removeObject() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    
    try {
      final response = await api.removeById(...);
      // Handle success
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Your UI
        if (_isLoading)
          Center(child: CircularProgressIndicator()),
        if (_errorMessage != null)
          Text(_errorMessage!, style: TextStyle(color: Colors.red)),
      ],
    );
  }
}
```

### 4. Image Display

Display base64 images in Flutter:

```dart
Widget buildImageFromBase64(String? base64String) {
  if (base64String == null) {
    return Placeholder();
  }
  
  return Image.memory(
    base64Decode(base64String),
    fit: BoxFit.contain,
  );
}

// Or using cached_network_image (if you serve images via URL)
Image.memory(
  base64Decode(base64String),
  cacheWidth: 800, // Resize for performance
  cacheHeight: 800,
)
```

### 5. Coordinate System

**Important:** Image coordinates are in **pixels**, with origin at **top-left** (0, 0).

- X increases from left to right
- Y increases from top to bottom
- When handling taps on images, ensure you're using the correct coordinate system

```dart
// Convert tap position to image coordinates
Offset getImageCoordinates(
  Offset tapPosition,
  Size imageDisplaySize,
  Size actualImageSize,
) {
  // Account for image scaling and positioning
  final scaleX = actualImageSize.width / imageDisplaySize.width;
  final scaleY = actualImageSize.height / imageDisplaySize.height;
  
  return Offset(
    tapPosition.dx * scaleX,
    tapPosition.dy * scaleY,
  );
}
```

### 6. Required Packages

Add these to your `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  http: ^1.1.0
  image_picker: ^1.0.0
  cached_network_image: ^3.3.0  # Optional, for image caching
```

---

## Testing

### Test Endpoints Manually

Use the interactive API docs at http://localhost:3000/docs to test endpoints manually.

### Test with Flutter

```dart
void main() async {
  final api = RemoveAPI();
  
  // Test find objects
  try {
    final response = await api.findObjects(
      imageBase64: '...', // Your base64 image
      objectLabel: 'person',
    );
    print('Found ${response.data?.objects.length} objects');
  } catch (e) {
    print('Error: $e');
  }
}
```

---

## Support & Troubleshooting

### Common Issues

1. **"Session not found"**
   - Session expired or invalid session_id
   - Solution: Create new session with find-objects

2. **"Either image or image_base64 must be provided"**
   - Missing image in request
   - Solution: Ensure either file or base64 is provided

3. **"Image file not found"**
   - Invalid image path or corrupted file
   - Solution: Verify image file exists and is valid

4. **Network errors**
   - Server not running or connection issues
   - Solution: Check server is running on localhost:3000

### Getting Help

- Check server logs for detailed error messages
- Use `/docs` endpoint for interactive testing
- Verify request format matches examples above

---

## Changelog

**Version 1.0.0** (Current)
- Initial release
- Remove endpoints (find, by-id, by-points, direct)
- Move endpoints (find, initialize, execute)
- Session-based state management
- Base64 and multipart file upload support

---

**Last Updated:** [Current Date]
**API Version:** 1.0.0


