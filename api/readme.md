# CosXL Edit API Usage Guide

## Starting the Server

```bash
python server.py
```

The server will start on `http://localhost:8000`

## Endpoint: `/cosxl_edit`

### Method: POST

### Parameters

| Parameter | Type | Required | Default | Description |
|-----------|------|----------|---------|-------------|
| `image` | File | Yes | - | Image file to edit (PNG, JPEG, etc.) |
| `prompt` | String | Yes | - | Edit instructions (e.g., "make it a cloudy day") |
| `negative_prompt` | String | No | "" | Things to avoid in the edited image |
| `guidance_scale` | Float | No | 7.0 | Guidance scale for generation |
| `steps` | Integer | No | 20 | Number of inference steps (10-50) |

### Response

Returns a PNG image file with the edited result.

---

## Usage Examples

### 1. Using cURL

```bash
curl -X POST "http://localhost:8000/cosxl_edit" \
  -F "image=@your_image.png" \
  -F "prompt=make it a cloudy day" \
  -o edited_output.png
```

With all parameters:
```bash
curl -X POST "http://localhost:8000/cosxl_edit" \
  -F "image=@your_image.png" \
  -F "prompt=make the earring fancier" \
  -F "negative_prompt=blurry, low quality" \
  -F "guidance_scale=7.5" \
  -F "steps=25" \
  -o edited_output.png
```

### 2. Using Python requests

```python
import requests

url = "http://localhost:8000/cosxl_edit"

with open("your_image.png", "rb") as f:
    files = {"image": f}
    data = {
        "prompt": "make it a cloudy day",
        "negative_prompt": "",
        "guidance_scale": 7.0,
        "steps": 20
    }
    
    response = requests.post(url, files=files, data=data)
    
    if response.status_code == 200:
        with open("edited_output.png", "wb") as out:
            out.write(response.content)
        print("Image edited successfully!")
    else:
        print(f"Error: {response.status_code}")
        print(response.text)
```

### 3. Using JavaScript (fetch)

```javascript
const formData = new FormData();
formData.append('image', fileInput.files[0]);
formData.append('prompt', 'make it a cloudy day');
formData.append('negative_prompt', '');
formData.append('guidance_scale', '7.0');
formData.append('steps', '20');

fetch('http://localhost:8000/cosxl_edit', {
    method: 'POST',
    body: formData
})
.then(response => response.blob())
.then(blob => {
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'edited_image.png';
    a.click();
});
```

### 4. Using FastAPI Interactive Docs

1. Start the server: `python server.py`
2. Open your browser and go to: `http://localhost:8000/docs`
3. Click on `/cosxl_edit` endpoint
4. Click "Try it out"
5. Upload an image file and fill in the parameters
6. Click "Execute"
7. Download the result image

---

## Other Endpoints

### GET `/health`

Check if the server is running and models are loaded.

```bash
curl http://localhost:8000/health
```

Response:
```json
{
  "status": "healthy",
  "models_loaded": true
}
```

### GET `/`

Get API information and available endpoints.

```bash
curl http://localhost:8000/
```

---

## Error Handling

The API returns appropriate HTTP status codes:

- `200`: Success - image edited successfully
- `400`: Bad Request - invalid parameters (e.g., steps out of range)
- `500`: Internal Server Error - processing error

Error responses include a JSON object with error details:
```json
{
  "detail": "Error message here"
}
```


