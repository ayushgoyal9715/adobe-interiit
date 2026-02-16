import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lottie/lottie.dart';

import '../../../core/models/image_state.dart';
import '../../../core/theme/app_theme.dart';
import '../../agent/agent_orchestrator.dart';
import '../../agent/providers/voice_input_provider.dart';
import '../../agent/services/voice_input_service.dart';
import '../widgets/animated_mic_button.dart';

class VideoTestScreen extends ConsumerStatefulWidget {
  final Offset micButtonStartPosition;

  const VideoTestScreen({
    super.key,
    this.micButtonStartPosition = const Offset(0.5, 0.5),
  });

  @override
  ConsumerState<VideoTestScreen> createState() => _VideoTestScreenState();
}

class _VideoTestScreenState extends ConsumerState<VideoTestScreen>
    with TickerProviderStateMixin {
  static const int _frameCount = 300;
  static const int _frameRate = 30;

  late final List<String> _framePaths = List.generate(
    _frameCount,
    (index) => 'assets/png/frame_${(index + 1).toString().padLeft(4, '0')}.png',
  );

  bool _isInitialized = false;
  bool _hasError = false;
  int _currentFrameIndex = 0;
  double? _frameAspectRatio;
  Ticker? _frameTicker;
  Duration _lastFrameTick = Duration.zero;
  final Map<int, ImageProvider> _precachedFrames = {};
  static const int _precacheWindow = 10; // Precache 10 frames ahead/behind
  List<Color> _extractedColors = [
    const Color(0xFF8B5CF6), // Vibrant purple
    const Color.fromARGB(255, 11, 3, 7), // Pink/magenta
    const Color.fromARGB(255, 0, 1, 5), // Electric blue
    const Color.fromARGB(255, 1, 1, 12), // Indigo
  ];
  Timer? _colorExtractionTimer;
  late AnimationController _expansionController;
  late Animation<double> _expansionAnimation;
  late Offset _micEndPosition;
  bool _micEndInitialized = false;

  // Voice input state
  final VoiceInputService _voiceService = VoiceInputService.instance;
  late final AgentOrchestrator _orchestrator;
  final ImageState _imageState = ImageState();
  final ImagePicker _imagePicker = ImagePicker();
  bool _voiceInitialized = false;
  bool _isListening = false;
  bool _isProcessing = false;
  String? _transcript;
  String? _errorMessage;

  // Text input mode state
  bool _isTextInputMode = false;
  TextEditingController? _textInputController;

  // Request cancellation
  Completer<void>? _currentRequestCompleter;

  // Image upload state
  String? _pendingPrompt;

  // Animation controllers for transcript
  late AnimationController _transcriptFadeController;

  // Animation controller for video collapse
  late AnimationController _collapseController;
  late Animation<double> _collapseAnimation;
  bool _showLottie = false;

  Duration get _frameInterval =>
      Duration(microseconds: Duration.microsecondsPerSecond ~/ _frameRate);

  @override
  void initState() {
    super.initState();
    _orchestrator = AgentOrchestrator();

    _expansionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _expansionAnimation = CurvedAnimation(
      parent: _expansionController,
      curve: Curves.easeOutCubic,
    );

    _transcriptFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _collapseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _collapseAnimation = CurvedAnimation(
      parent: _collapseController,
      curve: Curves.easeInOutCubic,
    );

    // Listen for collapse animation to show lottie before completion (at 90%)
    _collapseController.addListener(() {
      if (mounted &&
          _isProcessing &&
          _collapseController.value >= 0.9 &&
          !_showLottie) {
        setState(() {
          _showLottie = true;
        });
      }
    });

    // Initialize text input controller
    _textInputController = TextEditingController();

    // Don't start expansion animation here - wait for first frame to load
    _initializeSequence();
  }

  Future<void> _initializeSequence() async {
    try {
      final firstFramePath = _framePaths.first;
      final byteData = await rootBundle.load(firstFramePath);
      final image = await decodeImageFromList(byteData.buffer.asUint8List());

      if (!mounted) {
        return;
      }

      setState(() {
        _frameAspectRatio = image.width / image.height;
        _isInitialized = true;
      });

      // Precache initial batch of frames
      _precacheFrameWindow(0);

      // Precache more frames in background for smoother playback
      _precacheInitialFrames();

      _startFrameTicker();
      _startColorExtraction();

      // Start expansion animation once the first frame is ready
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          _expansionController.forward();
        }
      });

      // Initialize voice input after UI is ready
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          _initVoiceInput();
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  Future<void> _initVoiceInput() async {
    final voiceNotifier = ref.read(voiceInputProvider.notifier);
    voiceNotifier.reset();

    final available = await _voiceService.ensureAvailable();
    voiceNotifier.setAvailability(available);

    if (!mounted) return;

    setState(() {
      _voiceInitialized = true;
    });

    // Auto-start listening
    _startListening();
  }

  Future<void> _startListening() async {
    if (!_voiceInitialized) return;

    setState(() {
      _isListening = true;
      _errorMessage = null;
    });
    _transcriptFadeController.forward();

    final voiceNotifier = ref.read(voiceInputProvider.notifier);
    voiceNotifier.setListening(true);

    try {
      await _voiceService.startListening(
        onResult: (partial) {
          if (mounted) {
            setState(() {
              _transcript = partial;
            });
            voiceNotifier.setTranscript(partial);
          }
        },
        onFinalResult: (finalText) {
          if (mounted) {
            setState(() {
              _transcript = finalText;
              _isListening = false;
            });
            voiceNotifier
              ..setTranscript(finalText)
              ..setListening(false);

            // Auto-process after a short delay when speech stops
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted && finalText.trim().isNotEmpty) {
                _processVoiceInput(finalText.trim());
              }
            });
          }
        },
        onError: (message) {
          if (mounted) {
            setState(() {
              _errorMessage = message;
              _isListening = false;
            });
            voiceNotifier
              ..setError(message)
              ..setListening(false);
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to start voice input: $e';
          _isListening = false;
        });
        voiceNotifier
          ..setError('Failed to start voice input: $e')
          ..setListening(false);
      }
    }
  }

  Future<void> _processVoiceInput(String prompt) async {
    if (prompt.isEmpty) return;

    // Check if image is selected
    if (_imageState.selectedImage == null) {
      // Store the prompt and show inline upload UI
      setState(() {
        _pendingPrompt = prompt;
        _isProcessing = false;
        _showLottie = false;
      });
      await _voiceService.stopListening();
      ref.read(voiceInputProvider.notifier).setProcessing(false);
      return;
    }

    // Cancel any previous request
    _currentRequestCompleter?.complete();
    _currentRequestCompleter = Completer<void>();

    setState(() {
      _isProcessing = true;
      _showLottie = false;
      _errorMessage = null;
    });

    // Start collapse animation
    _collapseController.forward(from: 0.0);

    await _voiceService.stopListening();
    ref.read(voiceInputProvider.notifier).setProcessing(true);

    // Trigger the agent orchestrator
    if (mounted) {
      try {
        await _orchestrator.startFromUserPrompt(context, prompt);
        // Check if request was cancelled
        if (_currentRequestCompleter?.isCompleted == true) {
          return;
        }
      } catch (error) {
        // Handle Gemini API errors
        if (mounted &&
            (_currentRequestCompleter == null ||
                !_currentRequestCompleter!.isCompleted)) {
          setState(() {
            _isProcessing = false;
            _errorMessage = 'Please speak or type again';
            _transcript = null;
            _showLottie = false;
          });
          _collapseController.reset();
          ref.read(voiceInputProvider.notifier).setProcessing(false);
        }
        return;
      }
    }
  }

  void _onMicTap() {
    // Cancel any ongoing request first
    _currentRequestCompleter?.complete();

    if (_isProcessing) {
      // Cancel ongoing request and restart listening
      setState(() {
        _isProcessing = false;
        _showLottie = false;
        _transcript = null;
        _errorMessage = null;
      });
      _collapseController.reset();
      ref.read(voiceInputProvider.notifier).setProcessing(false);
      // Start listening again after cancelling
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          ref.read(voiceInputProvider.notifier).reset();
          _startListening();
        }
      });
      return;
    }

    if (_isListening) {
      // Stop listening immediately and update state
      setState(() {
        _isListening = false;
      });
      _voiceService.stopListening();
      ref.read(voiceInputProvider.notifier).setListening(false);

      final transcript = _transcript;
      if (transcript != null && transcript.trim().isNotEmpty) {
        _processVoiceInput(transcript.trim());
      } else {
        // If no transcript, just stop - user can click again to restart
        setState(() {
          _transcript = null;
          _errorMessage = null;
        });
      }
    } else {
      // Switch back to voice mode if in text input mode
      if (_isTextInputMode) {
        setState(() {
          _isTextInputMode = false;
          _textInputController?.clear();
        });
      }
      // Restart listening - clear previous state
      setState(() {
        _transcript = null;
        _errorMessage = null;
      });
      ref.read(voiceInputProvider.notifier).reset();
      _startListening();
    }
  }

  void _onCancelTap() {
    // Cancel any ongoing request
    _currentRequestCompleter?.complete();
    _voiceService.stopListening();
    Navigator.of(context).pop();
  }

  void _onKeyboardTap() {
    // Stop listening if active
    if (_isListening) {
      _voiceService.stopListening();
      ref.read(voiceInputProvider.notifier).setListening(false);
    }

    // Switch to text input mode
    setState(() {
      _isTextInputMode = true;
      _isListening = false;
      _transcript = null;
      _errorMessage = null;
    });
  }

  void _onTextSubmitted(String text) {
    if (text.trim().isEmpty) return;

    // Clear text input mode
    setState(() {
      _isTextInputMode = false;
    });

    // Process the text input
    _processVoiceInput(text.trim());
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (image != null && mounted) {
        await _imageState.setSelectedImage(File(image.path));
        _onImageSelected();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to pick image: $e';
          _pendingPrompt = null;
        });
      }
    }
  }

  Future<void> _takePhotoWithCamera() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
      );
      if (image != null && mounted) {
        await _imageState.setSelectedImage(File(image.path));
        _onImageSelected();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to take photo: $e';
          _pendingPrompt = null;
        });
      }
    }
  }

  void _onImageSelected() {
    if (_pendingPrompt != null && mounted) {
      // Process the stored prompt
      final prompt = _pendingPrompt!;
      setState(() {
        _pendingPrompt = null;
      });
      _processVoiceInput(prompt);
    } else {
      setState(() {
        _pendingPrompt = null;
      });
    }
  }

  void _cancelImageUpload() {
    setState(() {
      _pendingPrompt = null;
      _isProcessing = false;
      _errorMessage = null;
      _transcript = null;
    });
    _collapseController.reset();
    ref.read(voiceInputProvider.notifier).setProcessing(false);
    // Restart listening
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        ref.read(voiceInputProvider.notifier).reset();
        _startListening();
      }
    });
  }

  void _precacheInitialFrames() {
    // Precache first 30 frames in batches to reduce initial lag
    Future.microtask(() async {
      for (int i = 0; i < 30 && i < _framePaths.length; i++) {
        if (!mounted) break;
        if (_precachedFrames.containsKey(i)) continue;

        final framePath = _framePaths[i];
        final imageProvider = AssetImage(framePath);
        _precachedFrames[i] = imageProvider;

        try {
          await precacheImage(imageProvider, context);
        } catch (_) {
          // Ignore precaching errors
        }

        // Small delay to avoid blocking the UI
        if (i % 5 == 0) {
          await Future.delayed(const Duration(milliseconds: 10));
        }
      }
    });
  }

  void _precacheFrameWindow(int centerIndex) {
    if (!mounted) return;

    // Precache frames in a window around the current frame
    for (int i = -_precacheWindow; i <= _precacheWindow; i++) {
      final frameIndex =
          (centerIndex + i + _framePaths.length) % _framePaths.length;

      if (!_precachedFrames.containsKey(frameIndex)) {
        final framePath = _framePaths[frameIndex];
        final imageProvider = AssetImage(framePath);
        _precachedFrames[frameIndex] = imageProvider;

        // Precache the image (fire and forget)
        precacheImage(imageProvider, context).catchError((_) {
          // Ignore precaching errors
        });
      }
    }

    // Clean up old frames outside the window to save memory
    final keysToRemove = _precachedFrames.keys.where((key) {
      final distance =
          ((key - centerIndex + _framePaths.length) % _framePaths.length);
      final reverseDistance =
          ((centerIndex - key + _framePaths.length) % _framePaths.length);
      return distance > _precacheWindow * 2 &&
          reverseDistance > _precacheWindow * 2;
    }).toList();

    for (final key in keysToRemove) {
      _precachedFrames.remove(key);
    }
  }

  void _startFrameTicker() {
    _frameTicker?.dispose();
    _lastFrameTick = Duration.zero;
    _frameTicker = createTicker((elapsed) {
      if (!_isInitialized || !mounted) return;

      if (_lastFrameTick == Duration.zero) {
        _lastFrameTick = elapsed;
        return;
      }

      final elapsedSinceLast = elapsed - _lastFrameTick;
      final frameSteps =
          elapsedSinceLast.inMicroseconds ~/ _frameInterval.inMicroseconds;

      if (frameSteps > 0) {
        _lastFrameTick = elapsed;
        final newIndex = (_currentFrameIndex + frameSteps) % _framePaths.length;

        // Only update if frame actually changed
        if (newIndex != _currentFrameIndex) {
          setState(() {
            _currentFrameIndex = newIndex;
          });
          // Precache frames around the new position (async, don't block)
          Future.microtask(() => _precacheFrameWindow(newIndex));
        }
      }
    })..start();
  }

  void _startColorExtraction() {
    // Keep gradient colors lively by updating them periodically.
    _colorExtractionTimer?.cancel();
    _colorExtractionTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _refreshExtractedColors();
    });
  }

  void _refreshExtractedColors() {
    if (!mounted) return;
    setState(() {
      _extractedColors = [
        const Color.fromARGB(255, 133, 96, 221), // Vibrant purple
        const Color.fromARGB(255, 50, 20, 69), // Pink/magenta
        const Color.fromARGB(255, 0, 1, 5), // Electric blue
        const Color.fromARGB(255, 1, 1, 12), // Indigo
      ];
    });
  }

  @override
  void dispose() {
    _colorExtractionTimer?.cancel();
    _frameTicker?.dispose();
    _expansionController.dispose();
    _transcriptFadeController.dispose();
    _collapseController.dispose();
    _voiceService.stopListening();
    _textInputController?.dispose();
    _currentRequestCompleter?.complete();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () {
          if (!_isProcessing && !_isListening) {
            Navigator.of(context).pop();
          }
        },
        child: _buildVideoSection(),
      ),
    );
  }

  void _computeMicEnd(BoxConstraints constraints, BuildContext context) {
    if (_micEndInitialized) return;

    final availableHeight = constraints.maxHeight;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;

    final y = (availableHeight - safeAreaBottom - 120) / availableHeight;

    _micEndPosition = Offset(0.5, y.clamp(0.0, 1.0));
    _micEndInitialized = true;
  }

  Widget _buildVideoSection() {
    if (_hasError) {
      return const Center(
        child: Text(
          'Error loading animation',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;

        // Compute mic end position once
        _computeMicEnd(constraints, context);
        final micEndPosition = _micEndPosition;

        const startSize = 60.0; // Starting size for expansion

        // Calculate content dimensions once frames are ready
        double videoWidth = startSize;
        double videoHeight = startSize;
        double videoCenterX = availableWidth / 2;
        double videoCenterY = availableHeight * 0.15 + startSize / 2;

        if (_isInitialized && _frameAspectRatio != null) {
          final frameAspectRatio = _frameAspectRatio!;

          if (availableWidth / availableHeight > frameAspectRatio) {
            // Height is the limiting factor
            videoHeight = availableHeight;
            videoWidth = videoHeight * frameAspectRatio;
          } else {
            // Width is the limiting factor
            videoWidth = availableWidth;
            videoHeight = videoWidth / frameAspectRatio;
          }

          final videoTop =
              availableHeight * 0.15; // Top section with some offset
          videoCenterX = availableWidth / 2;
          videoCenterY = videoTop + videoHeight / 2;
        }

        // Calculate mic button pixel position for transcript positioning
        final micPixelY = micEndPosition.dy * availableHeight;

        return Stack(
          fit: StackFit.expand,
          children: [
            // Always show black background to prevent red error screen
            Container(color: Colors.black),
            // Gradient background that matches video colors - animated expansion/collapse
            // Keep visible until Lottie is fully shown
            if (_isInitialized &&
                (!_showLottie ||
                    (_isProcessing && _collapseController.value < 0.95)))
              AnimatedBuilder(
                animation: _isProcessing
                    ? _collapseAnimation
                    : _expansionAnimation,
                builder: (context, child) {
                  final expansionScale = _expansionAnimation.value;
                  final collapseScale = _isProcessing
                      ? (1.0 - _collapseAnimation.value)
                      : 1.0;
                  final scale = expansionScale * collapseScale;

                  // Calculate the maximum size needed to cover the entire screen diagonally
                  final diagonal = math.sqrt(
                    availableWidth * availableWidth +
                        availableHeight * availableHeight,
                  );
                  final maxSize =
                      diagonal * 1.5; // Extra margin to ensure full coverage
                  final currentSize = startSize + (maxSize - startSize) * scale;

                  return Positioned(
                    left: videoCenterX - currentSize / 2,
                    top: videoCenterY - currentSize / 2,
                    child: Opacity(
                      opacity: (_isProcessing ? collapseScale : 1.0).clamp(
                        0.0,
                        1.0,
                      ),
                      child: ClipOval(
                        child: SizedBox(
                          width: currentSize,
                          height: currentSize,
                          child: _buildGradientBackground(),
                        ),
                      ),
                    ),
                  );
                },
              ),
            // PNG sequence - animated expansion/collapse from center
            // Keep visible until Lottie is fully shown
            if (_isInitialized &&
                (!_showLottie ||
                    (_isProcessing && _collapseController.value < 0.95)))
              AnimatedBuilder(
                animation: _isProcessing
                    ? _collapseAnimation
                    : _expansionAnimation,
                builder: (context, child) {
                  final expansionScale = _expansionAnimation.value;
                  final collapseScale = _isProcessing
                      ? (1.0 - _collapseAnimation.value)
                      : 1.0;
                  final scale = expansionScale * collapseScale;

                  final currentWidth =
                      startSize + (videoWidth - startSize) * scale;
                  final currentHeight =
                      startSize + (videoHeight - startSize) * scale;
                  final currentTop = videoCenterY - currentHeight / 2;
                  final currentLeft = videoCenterX - currentWidth / 2;

                  return Positioned(
                    top: currentTop,
                    left: currentLeft,
                    child: Opacity(
                      opacity: (_isProcessing ? collapseScale : 1.0).clamp(
                        0.0,
                        1.0,
                      ),
                      child: SizedBox(
                        width: currentWidth,
                        height: currentHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            scale < 1.0 ? startSize / 2 : 0,
                          ),
                          child: ShaderMask(
                            shaderCallback: (Rect bounds) {
                              // Fade top and bottom edges
                              return LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: const [
                                  Colors.transparent,
                                  Colors.white,
                                  Colors.white,
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.15, 0.85, 1.0],
                              ).createShader(bounds);
                            },
                            blendMode: BlendMode.dstIn,
                            child: ShaderMask(
                              shaderCallback: (Rect bounds) {
                                // Fade left and right edges
                                return LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: const [
                                    Colors.transparent,
                                    Colors.white,
                                    Colors.white,
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.15, 0.85, 1.0],
                                ).createShader(bounds);
                              },
                              blendMode: BlendMode.dstIn,
                              child: RepaintBoundary(
                                child: Image(
                                  image:
                                      _precachedFrames[_currentFrameIndex] ??
                                      AssetImage(
                                        _framePaths[_currentFrameIndex],
                                      ),
                                  fit: BoxFit.cover,
                                  gaplessPlayback: true,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            // Lottie loading animation when processing (appears before collapse completes)
            if (_showLottie ||
                (_isProcessing && _collapseController.value >= 0.9))
              _buildProcessingLottieAnimation(
                availableWidth,
                availableHeight,
                videoCenterX,
                videoCenterY,
                _isProcessing && !_showLottie
                    ? (_collapseController.value - 0.9) * 10
                    : 1.0,
              ),
            // Transcript display above mic button (or upload UI when prompt is pending)
            _buildTranscriptDisplay(micPixelY, availableWidth),
            // Bottom action buttons
            _buildBottomButtons(availableHeight, availableWidth),
            // Animated mic button with voice state (or upload button when prompt is pending)
            _buildMicButtonWithState(micEndPosition),
          ],
        );
      },
    );
  }

  Widget _buildBottomButtons(double screenHeight, double screenWidth) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final safeAreaBottom = MediaQuery.of(context).padding.bottom;
    final keyboardHeight = MediaQuery.of(context).viewInsets.bottom;

    // Hide buttons when keyboard is visible
    if (keyboardHeight > 0) {
      return const SizedBox.shrink();
    }

    return Positioned(
      left: 0,
      right: 0,
      bottom: safeAreaBottom + 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Cancel button (left)
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: _buildActionButton(
              icon: Icons.close_rounded,
              onTap: _onCancelTap,
              colors: colors,
            ),
          ),
          // Keyboard button (right)
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: _buildActionButton(
              icon: Icons.keyboard_rounded,
              onTap: _onKeyboardTap,
              colors: colors,
              isActive: _isTextInputMode,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required VoidCallback onTap,
    required AppColors colors,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          color: isActive
              ? colors.accent.withValues(alpha: 0.2)
              : colors.panel.withValues(alpha: 0.8),
          shape: BoxShape.circle,
          border: Border.all(
            color: isActive
                ? colors.accent
                : colors.accent.withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Icon(
          icon,
          color: isActive ? colors.accent : Colors.white,
          size: 24,
        ),
      ),
    );
  }

  Widget _buildTranscriptDisplay(double micPixelY, double screenWidth) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final hasTranscript = _transcript != null && _transcript!.trim().isNotEmpty;
    final showHint = _isListening && !hasTranscript && !_isTextInputMode;
    final screenHeight = MediaQuery.of(context).size.height;

    return Positioned(
      top: screenHeight * 0.5,
      left: 32,
      right: 32,
      child: AnimatedOpacity(
        opacity:
            (hasTranscript ||
                showHint ||
                _errorMessage != null ||
                _isTextInputMode ||
                _pendingPrompt != null)
            ? 1.0
            : 0.0,
        duration: const Duration(milliseconds: 300),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_pendingPrompt != null)
              Text(
                'Image Required',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.8,
                  height: 1.4,
                  shadows: [
                    Shadow(
                      color: colors.accent.withValues(alpha: 0.5),
                      blurRadius: 20,
                    ),
                  ],
                ),
              )
            else if (_isTextInputMode)
              TextField(
                controller: _textInputController,
                autofocus: true,
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.8,
                  height: 1.4,
                ),
                decoration: InputDecoration(
                  hintText: 'Type your prompt...',
                  hintStyle: GoogleFonts.montserrat(
                    color: colors.muted.withValues(alpha: 2),
                    fontSize: 28,
                    fontWeight: FontWeight.w300,
                    letterSpacing: 0.8,
                  ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  suffixIcon: IconButton(
                    icon: Icon(Icons.send_rounded, color: colors.accent),
                    onPressed: () {
                      final text = _textInputController?.text ?? '';
                      if (text.trim().isNotEmpty) {
                        _onTextSubmitted(text.trim());
                      }
                    },
                  ),
                ),
                onSubmitted: _onTextSubmitted,
                maxLines: null,
              )
            else if (_errorMessage != null)
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 18,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.5,
                ),
              )
            else if (hasTranscript)
              Text(
                _transcript!,
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.8,
                  height: 1.4,
                  shadows: [
                    Shadow(
                      color: colors.accent.withValues(alpha: 0.5),
                      blurRadius: 20,
                    ),
                  ],
                ),
              )
            else if (showHint)
              _buildListeningText(colors),
          ],
        ),
      ),
    );
  }

  Widget _buildListeningText(AppColors colors) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.7, end: 1.0),
      duration: const Duration(milliseconds: 1500),
      curve: Curves.easeInOut,
      builder: (context, value, child) {
        return Text(
          'Listening...',
          textAlign: TextAlign.center,
          style: GoogleFonts.montserrat(
            color: Colors.white.withValues(alpha: value),
            fontSize: 28,
            fontWeight: FontWeight.w500,
            letterSpacing: 2,
            shadows: [
              Shadow(
                color: colors.accent.withValues(alpha: 0.6 * value),
                blurRadius: 20,
              ),
            ],
          ),
        );
      },
      onEnd: () {
        if (mounted && _isListening && _transcript == null) {
          setState(() {});
        }
      },
    );
  }

  Widget _buildMicButtonWithState(Offset micEndPosition) {
    // Show upload button when prompt is pending, otherwise show mic button
    final showUpload = _pendingPrompt != null;

    return AnimatedMicButton(
      startPosition: widget.micButtonStartPosition,
      endPosition: micEndPosition,
      animationDuration: const Duration(milliseconds: 1200),
      showRipples: showUpload ? false : (_isListening && !_isProcessing),
      isListening: _isListening,
      showUploadIcon: showUpload,
      onTap: _isProcessing
          ? null
          : (showUpload
                ? () {
                    // Open gallery directly when upload button is tapped
                    _pickImageFromGallery();
                  }
                : _onMicTap),
    );
  }

  Widget _buildProcessingLottieAnimation(
    double availableWidth,
    double availableHeight,
    double centerX,
    double centerY,
    double initialOpacity,
  ) {
    // Lottie size - appears from the center of collapsed video
    final lottieSize = availableWidth * 0.6;

    return Positioned(
      left: centerX - lottieSize / 2,
      top: centerY - lottieSize / 2,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: initialOpacity, end: 1.0),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutBack,
        builder: (context, value, child) {
          return Transform.scale(
            scale: value.clamp(0.0, 1.0),
            child: Opacity(opacity: value.clamp(0.0, 1.0), child: child),
          );
        },
        child: SizedBox(
          width: lottieSize,
          height: lottieSize,
          child: Lottie.asset(
            'assets/lottie/Loading Dots Blue.json',
            fit: BoxFit.contain,
            repeat: true,
          ),
        ),
      ),
    );
  }

  Widget _buildGradientBackground() {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(
            0.0,
            -0.3,
          ), // Shifted to top center to align with video
          radius: 1.0,
          colors: [
            // Corner colors from video - vibrant purple, magenta, blue
            _extractedColors[0].withValues(alpha: 0.4), // Purple
            _extractedColors[1].withValues(alpha: 0.35), // Magenta
            _extractedColors[2].withValues(alpha: 0.3), // Blue
            _extractedColors[3].withValues(alpha: 0.25), // Indigo
            // Transition to dark blue
            const Color(0xFF0A0E27).withValues(alpha: 0.8), // Very dark blue
            // Finally to black at edges
            Colors.black,
          ],
          stops: const [0.0, 0.25, 0.45, 0.6, 0.85, 1.0],
        ),
      ),
    );
  }
}
