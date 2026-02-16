import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../widgets/manual_mapping_pad.dart';
import '../widgets/mapping_canvas.dart';
import '../widgets/navigation_bar.dart';
import '../widgets/prompt_input.dart';
import '../widgets/tools_palette.dart';

class ImageMappingScreen extends StatefulWidget {
  const ImageMappingScreen({super.key, required this.imageFile});

  final File imageFile;

  @override
  State<ImageMappingScreen> createState() => _ImageMappingScreenState();
}

class _ImageMappingScreenState extends State<ImageMappingScreen> {
  Offset _normalizedThumbPosition = const Offset(0.5, 0.5);
  Size? _imageSize;
  bool _isImageLoading = true;
  bool _showToolsPanel = false;
  int _selectedNavIndex = 0;

  static final _navItems = [
    MappingNavItem(icon: Icons.style_outlined, label: 'vortex'),
    MappingNavItem(icon: Icons.auto_awesome, label: 'luminar'),
    MappingNavItem(icon: Icons.blur_on_rounded, label: 'stadient'),
    MappingNavItem(icon: Icons.water_drop_outlined, label: 'flow'),
    MappingNavItem(icon: Icons.waves_outlined, label: 'spectrum'),
  ];

  static final _toolOptions = [
    ToolOption(icon: Icons.crop_rotate, label: 'crop &\nrotate'),
    ToolOption(icon: Icons.water_drop_outlined, label: 'saturation'),
    ToolOption(icon: Icons.brush_outlined, label: 'paint\nbrush'),
    ToolOption(icon: Icons.exposure_outlined, label: 'exposure'),
    ToolOption(icon: Icons.brightness_6_outlined, label: 'brightness'),
    ToolOption(icon: Icons.contrast_outlined, label: 'contrast'),
    ToolOption(icon: Icons.change_history_outlined, label: 'sharp'),
  ];



  @override
  void initState() {
    super.initState();
    _loadImageSize();
  }

  Future<void> _loadImageSize() async {
    try {
      final bytes = await widget.imageFile.readAsBytes();
      final completer = Completer<Size>();
      ui.decodeImageFromList(
        bytes,
        (ui.Image image) => completer.complete(Size(
          image.width.toDouble(),
          image.height.toDouble(),
        )),
      );
      final size = await completer.future;
      if (!mounted) return;
      setState(() => _imageSize = size);
    } catch (error) {
      if (!mounted) return;
      SnackbarUtils.showError(context, 'Unable to load image: $error');
    } finally {
      if (mounted) {
        setState(() => _isImageLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const imageMarkerSize = 48.0;
    const controlIndicatorSize = 32.0;

    if (_isImageLoading) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(child: LottieLoadingWidget(width: 80, height: 80)),
      );
    }

    if (_imageSize == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: const Center(
          child: Text(
            'Image could not be loaded. Please go back and try again.',
            style: TextStyle(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final controlPadSize = (mediaQuery.size.width * 0.55).clamp(200, 260);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 8),
                const PromptInput(),
                const SizedBox(height: 20),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: AppTheme.divider),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: MappingCanvas(
                                imageFile: widget.imageFile,
                                imageSize: _imageSize!,
                                normalizedPosition: _normalizedThumbPosition,
                                markerSize: imageMarkerSize,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Move your thumb inside the control pad to reposition the marker.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                        const SizedBox(height: 16),
                        ManualMappingPad(
                          normalizedPosition: _normalizedThumbPosition,
                          onPositionChanged: (value) {
                            setState(() {
                              _normalizedThumbPosition = value;
                            });
                          },
                          size: controlPadSize.toDouble(),
                          indicatorSize: controlIndicatorSize,
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                MappingBottomNav(
                  items: _navItems,
                  selectedIndex: _selectedNavIndex,
                  onItemSelected: (index) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedNavIndex = index;
                      _showToolsPanel = false;
                    });
                  },
                  onToolsTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _showToolsPanel = !_showToolsPanel);
                  },
                  toolsActive: _showToolsPanel,
                ),
                const SizedBox(height: 12),
              ],
            ),
            Positioned(
              top: 140,
              right: 12,
              child: ToolsPalette(
                visible: _showToolsPanel,
                options: _toolOptions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
