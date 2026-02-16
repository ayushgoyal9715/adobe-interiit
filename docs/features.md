# Features Documentation

This document provides a comprehensive overview of all core features in the application, including their subfeatures, adjustment parameters, and workflows.

---

## Spatial Edit

Spatial Edit is a powerful image editing feature that allows you to manipulate lighting, focus, and object placement within your images using depth-aware processing.

### Main Features

#### Lighting Mode

Lighting mode provides various lighting effects that can be applied to different depth zones of your image.

**Subfeatures:**
- Tunnel Lighting
- Cone Spotlight
- Area Spotlighting
- Zone Lighting

**Adjustment Parameters:**

**Tunnel Lighting:**
- **Depth** (0.0 - 1.0): Target depth for the tunnel lighting effect
- **Intensity** (0.0 - 2.0): Lighting intensity (0-200%)
- **Width** (0.05 - 0.5): Beam width (5-50%)
- **Softness** (1.0 - 20.0): Edge softness of the beam
- **Ambient** (0.0 - 1.0): Ambient light level (0-100%)

**Cone Spotlight:**
- **Cone Angle** (10° - 100°): Angle of the spotlight cone
- **Light X** (-100 - 200): Light source X position
- **Light Y** (-100 - 200): Light source Y position
- **Light Z** (-100 - 200): Light source Z position (depth)
- **Intensity** (0.0 - 10.0): Spotlight intensity (0-10x)
- **Background** (0.0 - 1.0): Background light intensity (0-100%)
- **Falloff** (0.1 - 5.0): Light falloff rate
- **Tap to Position**: Tap on image to position target or light source

**Area Spotlighting:**
- **Spread** (0.1 - 1.0): Spotlight spread area (10-100%)
- **Depth** (0.05 - 0.6): Depth tolerance (5-60%)
- **Blur** (0.1 - 1.5): Edge blur (10-150 pixels)
- **Intensity** (0.5 - 5.0): Spotlight intensity (50-500%)
- **Background** (0.0 - 1.0): Background light intensity (0-100%)
- **Falloff** (0.3 - 3.0): Light falloff rate
- **Tap to Position**: Tap on image to position spotlight center

**Zone Lighting:**
- **Configuration Parameters:**
  - **Width** (0.05 - 0.8): Zone bandwidth (5-80%)
  - **Angle** (0° - 360°): Rotation angle of the zone
  - **Tap to Set Center**: Tap on image to set zone center position
- **Zone Adjustments** (per zone: Center, Far, Near):
  - **Brightness** (-1.0 - 1.0): Brightness adjustment (-100% to +100%)
  - **Contrast** (-1.0 - 1.0): Contrast adjustment (-100% to +100%)
  - **Tint** (-1.0 - 1.0): Color tint adjustment (-100% to +100%)
  - **Warmth** (-1.0 - 1.0): Color warmth adjustment (-100% to +100%)

**Workflow:**
1. Select Lighting mode from the spatial mode navigation
2. Choose a lighting option (Tunnel Lighting, Cone Spotlight, Area Spotlighting, or Zone Lighting)
3. For Cone Spotlight or Area Spotlighting, tap on the image to position the light
4. For Zone Lighting:
   - Configure zone width and angle
   - Tap on image to set zone center
   - Select a region (Center, Far, or Near) to adjust
   - Adjust brightness, contrast, tint, and warmth for the selected region
5. Use parameter sliders to fine-tune the lighting effect
6. Preview the result in real-time
7. Save or cancel the changes


#### Remove Mode

Remove mode allows you to remove unwanted objects or elements from your image.

**Subfeatures:**
- Draw: Draw directly on the image to mark areas for removal
- Mask: Use tap-to-select masking (SAM) to automatically select objects

**Workflow:**
1. Select Remove mode from the spatial mode navigation
2. Choose removal method:
   - **Draw**: Draw on the image to mark areas for removal
   - **Mask**: Tap on objects in the image to automatically select them
3. Adjust the selection as needed
4. Process the removal
5. Preview the result
6. Save or cancel the changes

#### Move Mode

Move mode allows you to relocate objects within your image while maintaining spatial context.

**Adjustment Parameters:**
- **Depth Aware** (boolean): Enable depth-aware movement for more realistic placement

**Workflow:**
1. Select Move mode from the spatial mode navigation
2. Tap on the object you want to move (uses SAM for automatic selection)
3. Tap on the destination location where you want to place the object
4. Optionally enable/disable depth-aware mode
5. Preview the result
6. Save or cancel the changes

---

## Magic Transfer

Magic Transfer allows you to transform images using AI-powered scene transfer, object manipulation, and colorization techniques.

### Main Features

#### Scene Mode

Scene mode enables you to transfer the style or ambiance of a scene to your image using either text prompts or reference images.

**Subfeatures:**

**Via Text Prompt:**
- With Masking
  - Apply to Object
  - Apply to Background
- Without Masking

**Via Reference Image:**
- With Masking
  - Apply to Object
  - Apply to Background
- Without Masking

**Workflow:**
1. Select Scene mode from the mode buttons
2. Choose input method:
   - **Text Prompt**: Enter a text description of the desired scene
   - **Reference Image**: Select a reference image (prompt is auto-extracted)
3. Optionally enable masking:
   - Tap on image to create mask using SAM
   - Choose apply mode (Object or Background)
4. Tap "Transfer Scene" to apply the transformation
5. Preview the result
6. Save or cancel the changes

#### Object Mode

Object mode allows you to manipulate specific objects within your image.

**Workflow:**
1. Select Object mode from the mode buttons
2. Configure object manipulation settings
3. Process the transformation
4. Preview the result
5. Save or cancel the changes

#### Recolor Mode

Recolor mode enables AI-powered colorization of images with optional masking support.

**Subfeatures:**
- With Masking
- Without Masking

**Workflow:**
1. Select Recolor mode from the mode buttons
2. Optionally enable masking:
   - Tap on image to create mask using SAM
3. Tap "Colorize Image" or "Colorize Masked Area" to apply colorization
4. Preview the result
5. Save or cancel the changes

---

## Catalogue

Catalogue feature enables virtual try-on functionality, allowing you to generate images of models wearing different garments.

### Main Features

**Inputs:**
- Model Image: Select or use current image as model
- Garment Image: Select a garment image to try on

**Adjustment Parameters:**

**Basic:**
- **Prompt**: Text prompt template for generation
  - Default: `<MODEL> a person with fashion garment. <GARMENT> a garment. <TARGET> model with fashion garment`

**Advanced Parameters:**
- **Height** (default: 512): Output image height in pixels
- **Width** (default: 384): Output image width in pixels
- **Guidance Scale** (default: 3.5): Controls how closely the output follows the prompt
- **Num Inference Steps** (default: 30): Number of diffusion steps
- **Seed** (default: 0): Random seed for reproducibility
- **Show Type**: Display mode selection (e.g., "follow spatial image")

**Workflow:**
1. Open Catalogue screen
2. Select model image (or use current image from home screen)
3. Select garment image to try on
4. Optionally modify the prompt template
5. Adjust advanced parameters if needed
6. Tap "Generate Image" to create the virtual try-on result
7. Preview the generated image
8. Save the result to gallery or continue editing

---

## Notes

- All features support undo/redo functionality
- Long-press on preview images to view original image
- Features can be stacked - processed images become the base for subsequent edits
- Masking uses SAM (Segment Anything Model) for intelligent object selection
- Depth estimation is performed automatically for spatial features
- All parameters use debounced updates for smooth real-time preview

