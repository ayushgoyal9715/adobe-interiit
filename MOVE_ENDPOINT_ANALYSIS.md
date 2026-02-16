# Move Endpoint Documentation

## Overview

The `/api/v1/move` endpoint allows you to move objects within an image. It performs a single-step operation that:
1. Removes the object from its original position
2. Moves it to a new position
3. Applies depth-aware scaling (if enabled) to maintain realistic perspective
4. Blends the moved object seamlessly into the new location

## Endpoint Details

**URL:** `/api/v1/move`  
**Method:** `POST`  
**Content-Type:** `multipart/form-data` or `application/x-www-form-urlencoded`

## Request Parameters

### Required Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `start_x` | `int` | X coordinate of the mask center at the object's current position |
| `start_y` | `int` | Y coordinate of the mask center at the object's current position |
| `end_x` | `int` | X coordinate of the destination (where the mask center should be) |
| `end_y` | `int` | Y coordinate of the destination (where the mask center should be) |

### Image Input (One Required)

| Parameter | Type | Description |
|-----------|------|-------------|
| `image` | `File` | Original image file (JPEG, PNG, etc.) |
| `image_base64` | `string` | Base64-encoded image string (alternative to file upload) |

### Mask Input (One Required)

**IMPORTANT:** The mask should be **NON-DILATED** to preserve exact object boundaries. Dilation will be applied automatically during the removal process.

| Parameter | Type | Description |
|-----------|------|-------------|
| `mask` | `File` | Mask image file (grayscale, white pixels indicate object) |
| `mask_base64` | `string` | Base64-encoded mask image string (alternative to file upload) |

### Optional Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `use_depth_aware` | `bool` | `true` | Enable depth-aware scaling to maintain realistic perspective when moving objects to different depths |
| `depth_scale_factor` | `float` | `null` | Manual scale factor override (if provided, overrides automatic depth-based scaling) |
| `session_id` | `string` | `null` | Session ID for maintaining state across multiple requests (optional) |

## Coordinate System

- **Origin (0, 0)** is at the **top-left corner** of the image
- **X-axis** increases from left to right
- **Y-axis** increases from top to bottom
- Coordinates should represent the **center** of the mask/object

## How It Works

1. **Object Removal**: The object is removed from its original position using inpainting (LaMa model) with a dilated mask
2. **Object Extraction**: The object is extracted from the original image using the non-dilated mask
3. **Depth-Aware Processing** (if enabled):
   - Estimates depth maps for both source and target locations
   - Calculates depth difference
   - Applies scaling if depth difference is significant (> 0.1)
   - Scale factor is calculated as: `source_depth / target_depth` (clipped between 0.1 and 9.9)
4. **Translation**: The object is moved to the new position using the calculated offset
5. **Blending**: The moved object is blended into the background using guided filter blending for seamless integration

## Response Format

### Success Response (200 OK)

```json
{
  "success": true,
  "message": "Object moved successfully",
  "data": {
    "output_image_base64": "base64_encoded_image_string",
    "output_image_path": "/path/to/output/image.png",
    "offset_x": 150,
    "offset_y": -75,
    "scale_factor_applied": 1.2,
    "source_depth": 0.456,
    "target_depth": 0.380,
    "processing_time_ms": 2341,
    "mask_saved_path": "/path/to/mask.png",
    "dilated_mask_saved_path": "/path/to/dilated_mask.png",
    "session_id": "uuid-string"
  },
  "error": null
}
```

### Error Responses

#### 400 Bad Request - Missing Image
```json
{
  "success": false,
  "message": "Either image or image_base64 must be provided",
  "error": "Missing image input",
  "data": null
}
```

#### 400 Bad Request - Missing Mask
```json
{
  "success": false,
  "message": "Either mask or mask_base64 must be provided",
  "error": "Missing mask input",
  "data": null
}
```

#### 500 Internal Server Error
```json
{
  "success": false,
  "message": "Failed to move object",
  "error": "Error message details",
  "data": null
}
```

## Response Fields

| Field | Type | Description |
|-------|------|-------------|
| `output_image_base64` | `string` | Base64-encoded result image |
| `output_image_path` | `string` | File system path to the saved result image |
| `offset_x` | `int` | Horizontal offset applied (end_x - start_x) |
| `offset_y` | `int` | Vertical offset applied (end_y - start_y) |
| `scale_factor_applied` | `float` | Scale factor applied (1.0 if no scaling) |
| `source_depth` | `float` | Average depth at source location (null if depth-aware disabled) |
| `target_depth` | `float` | Depth at target location (null if depth-aware disabled) |
| `processing_time_ms` | `int` | Processing time in milliseconds |
| `mask_saved_path` | `string` | Path to saved non-dilated mask (for debugging) |
| `dilated_mask_saved_path` | `string` | Path to saved dilated mask (for debugging) |
| `session_id` | `string` | Session ID (can be used for subsequent requests) |

## Usage Examples

### Example 1: Using cURL with File Uploads

```bash
curl -X POST "http://localhost:8000/api/v1/move" \
  -F "image=@/path/to/image.jpg" \
  -F "mask=@/path/to/mask.png" \
  -F "start_x=100" \
  -F "start_y=200" \
  -F "end_x=300" \
  -F "end_y=150" \
  -F "use_depth_aware=true"
```

### Example 2: Using Python Requests

```python
import requests

url = "http://localhost:8000/api/v1/move"

# Prepare files
files = {
    'image': open('image.jpg', 'rb'),
    'mask': open('mask.png', 'rb')
}

# Prepare form data
data = {
    'start_x': 100,
    'start_y': 200,
    'end_x': 300,
    'end_y': 150,
    'use_depth_aware': True
}

response = requests.post(url, files=files, data=data)
result = response.json()

if result['success']:
    print(f"Object moved successfully!")
    print(f"Offset: ({result['data']['offset_x']}, {result['data']['offset_y']})")
    print(f"Scale factor: {result['data']['scale_factor_applied']}")
    # Save output image from base64
    import base64
    output_image_data = base64.b64decode(result['data']['output_image_base64'])
    with open('output.png', 'wb') as f:
        f.write(output_image_data)
else:
    print(f"Error: {result['error']}")
```

### Example 3: Using Base64 Encoding

```python
import requests
import base64

url = "http://localhost:8000/api/v1/move"

# Read and encode image
with open('image.jpg', 'rb') as f:
    image_base64 = base64.b64encode(f.read()).decode('utf-8')

# Read and encode mask
with open('mask.png', 'rb') as f:
    mask_base64 = base64.b64encode(f.read()).decode('utf-8')

# Prepare form data
data = {
    'image_base64': image_base64,
    'mask_base64': mask_base64,
    'start_x': 100,
    'start_y': 200,
    'end_x': 300,
    'end_y': 150,
    'use_depth_aware': True
}

response = requests.post(url, data=data)
result = response.json()
```

### Example 4: Disabling Depth-Aware Scaling

```python
import requests

url = "http://localhost:8000/api/v1/move"

files = {
    'image': open('image.jpg', 'rb'),
    'mask': open('mask.png', 'rb')
}

data = {
    'start_x': 100,
    'start_y': 200,
    'end_x': 300,
    'end_y': 150,
    'use_depth_aware': False  # Disable depth-aware scaling
}

response = requests.post(url, files=files, data=data)
```

### Example 5: Manual Scale Factor Override

```python
import requests

url = "http://localhost:8000/api/v1/move"

files = {
    'image': open('image.jpg', 'rb'),
    'mask': open('mask.png', 'rb')
}

data = {
    'start_x': 100,
    'start_y': 200,
    'end_x': 300,
    'end_y': 150,
    'use_depth_aware': True,
    'depth_scale_factor': 1.5  # Manually set scale factor to 1.5x
}

response = requests.post(url, files=files, data=data)
```

## Mask Requirements

### Mask Format
- **Format**: Grayscale image (PNG, JPEG, etc.)
- **Mode**: Single channel (L mode in PIL)
- **Values**: 
  - White pixels (255) = Object to move
  - Black pixels (0) = Background
- **Size**: Should match the image size (will be automatically resized if different)

### Important Notes
- Use **NON-DILATED** masks for best results
- The mask should accurately represent the object boundaries
- The mask will be automatically dilated during the removal process
- If the mask size doesn't match the image, it will be resized using nearest-neighbor interpolation

## Depth-Aware Scaling

When `use_depth_aware` is enabled (default), the endpoint:

1. **Estimates depth** at both source and target locations
2. **Calculates scale factor** based on depth ratio: `source_depth / target_depth`
3. **Applies scaling** only if depth difference > 0.1 (to avoid unnecessary scaling)
4. **Clips scale factor** between 0.1 and 9.9 for stability

### When to Use Depth-Aware Scaling
- ✅ Moving objects between different depth planes (foreground to background or vice versa)
- ✅ Maintaining realistic perspective in 3D scenes
- ✅ Moving objects closer/farther from the camera

### When to Disable
- ❌ Moving objects on the same depth plane
- ❌ When you want to maintain exact object size
- ❌ When depth estimation is unreliable

## Finding Objects First

Before using the `/move` endpoint, you may want to find objects in the image first using:

**Endpoint:** `/api/v1/move/find-objects`  
**Method:** `POST`

This endpoint uses Grounding DINO to detect objects and SAM to generate masks. See the main API documentation for details.

## Tips and Best Practices

1. **Mask Quality**: Ensure your mask accurately represents the object boundaries for best results
2. **Coordinate Accuracy**: Use the center of the mask/object for start and end coordinates
3. **Depth-Aware**: Enable depth-aware scaling for more realistic results when moving between depth planes
4. **Testing**: Test with `use_depth_aware=false` first if you're getting unexpected scaling
5. **Session Management**: Use `session_id` to maintain state across multiple operations
6. **Error Handling**: Always check the `success` field in the response before processing results

## Performance Considerations

- Processing time typically ranges from 1-5 seconds depending on image size
- Depth estimation adds ~0.5-1 second to processing time
- Larger images take longer to process
- Results are cached in the `outputs/temp/` directory

## Troubleshooting

### Issue: Object appears too large/small after moving
**Solution**: Check if depth-aware scaling is appropriate for your use case. Try disabling it or adjusting `depth_scale_factor`.

### Issue: Object has artifacts or poor blending
**Solution**: Ensure the mask accurately represents the object. The mask should be non-dilated and match the object boundaries precisely.

### Issue: Coordinates seem incorrect
**Solution**: Remember that coordinates use (0,0) at top-left, and should represent the center of the mask/object.

### Issue: Mask size mismatch
**Solution**: The mask will be automatically resized, but ensure it has the same aspect ratio as the image for best results.

## Related Endpoints

- `/api/v1/move/find-objects` - Find objects in an image before moving
- `/api/v1/remove/*` - Remove objects from images
- `/health` - Health check endpoint

## Version

**API Version:** 1.0.0  
**Last Updated:** 2024

