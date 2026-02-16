// Adobe Spatia HomeScreen
// - Large "Adobe Spatia" title with overflow menu
// - "New Project" label
// - Large rounded card with centered "+" icon
// - Three circular action buttons (Camera, Agent Mode mic, XYZ)
// - Recent Projects at bottom
// - Full bleed design with gradient background

import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dotted_border/dotted_border.dart';

import '../../../core/models/mock_models.dart';
import '../../../core/models/image_state.dart';
import '../../../core/models/saved_image.dart';
import '../../../core/widgets/recent_projects_row.dart';
import '../../../core/widgets/liquid_glass_widget.dart';
import '../../../core/utils/navigation_utils.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/providers/saved_images_provider.dart';
import '../../agent/providers/agent_plan_provider.dart';
import '../../settings/screens/settings_screen.dart';
import '../widgets/home_background_gradient.dart';
import '../widgets/ripple_effect.dart';
import 'video_test_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ImageState _imageState = ImageState();
  final ImagePicker _imagePicker = ImagePicker();
  final GlobalKey _micButtonKey = GlobalKey();
  bool _micButtonRipplesActive = false;

  @override
  void initState() {
    super.initState();
    // Hide system navigation bar for full bleed
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Refresh saved images when screen becomes visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(savedImagesProvider);
    });
  }

  @override
  void dispose() {
    // Restore system UI when leaving screen
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  Future<void> _onNewContentTap() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
      );
      if (image != null) {
        // Start image processing (non-blocking)
        _imageState.setSelectedImage(File(image.path));
        if (mounted) {
          // Navigate immediately - editor will show loading indicator
          navigateToEditor(context);
        }
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _onCameraTap() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
      );
      if (image != null) {
        // Start image processing (non-blocking)
        _imageState.setSelectedImage(File(image.path));
        if (mounted) {
          // Navigate immediately - editor will show loading indicator
          navigateToEditor(context);
        }
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Unable to access camera: $e', isError: true);
      }
    }
  }

  void _onProjectTap(MockProject project) {
    navigateToEditor(context);
  }

  void _onSavedImageTap(SavedImage savedImage) {
    // Open the saved image in editor
    _imageState.setSelectedImage(File(savedImage.filePath));
    navigateToEditor(context);
  }

  Widget _buildRecentProjects(WidgetRef ref) {
    final savedImagesAsync = ref.watch(savedImagesProvider);

    return savedImagesAsync.when(
      data: (savedImages) {
        print('[HomeScreen] Received ${savedImages.length} saved images from provider');
        
        if (savedImages.isNotEmpty) {
          // Debug: Print all saved images
          for (var i = 0; i < savedImages.length; i++) {
            print('  ${i + 1}. ${savedImages[i].filePath}');
          }
          
          // Show saved images (limit to 3)
          return RecentProjectsRow(
            savedImages: savedImages.take(3).toList(),
            onSavedImageTap: _onSavedImageTap,
          );
        } else {
          print('[HomeScreen] No saved images found, showing mock projects');
          // Fallback to mock projects if no saved images
          return RecentProjectsRow(
            projects: MockData.getRecentProjects(),
            onProjectTap: _onProjectTap,
          );
        }
      },
      loading: () {
        print('[HomeScreen] Loading saved images...');
        return const SizedBox(
          height: 64,
          child: Center(child: CircularProgressIndicator()),
        );
      },
      error: (error, stack) {
        print('[HomeScreen] Error loading saved images: $error');
        print('[HomeScreen] Stack trace: $stack');
        // On error, show mock projects
        return RecentProjectsRow(
          projects: MockData.getRecentProjects(),
          onProjectTap: _onProjectTap,
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    if (isError) {
      SnackbarUtils.showError(context, message);
    } else {
      SnackbarUtils.show(context, message);
    }
  }


  void _navigateToTestScreen() {
    // Activate ripples
    setState(() {
      _micButtonRipplesActive = true;
    });

    // Get mic button position
    final RenderBox? renderBox =
        _micButtonKey.currentContext?.findRenderObject() as RenderBox?;
    final Offset? buttonPosition = renderBox?.localToGlobal(Offset.zero);
    final Size? buttonSize = renderBox?.size;
    final screenSize = MediaQuery.of(context).size;

    // Calculate normalized positions
    final startPosition = buttonPosition != null && buttonSize != null
        ? Offset(
            (buttonPosition.dx + buttonSize.width / 2) / screenSize.width,
            (buttonPosition.dy + buttonSize.height / 2) / screenSize.height,
          )
        : const Offset(0.5, 0.5);

    // Navigate after a brief delay to show ripple
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) {
        Navigator.of(context).push(_createTestScreenRoute(startPosition)).then((
          _,
        ) {
          // Reset ripples when returning
          if (mounted) {
            setState(() {
              _micButtonRipplesActive = false;
            });
          }
        });
      }
    });
  }

  PageRoute _createTestScreenRoute(Offset micButtonStartPosition) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) =>
          VideoTestScreen(micButtonStartPosition: micButtonStartPosition),
      transitionDuration: const Duration(milliseconds: 1200),
      reverseTransitionDuration: const Duration(milliseconds: 800),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        // Fade transition
        final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
          CurvedAnimation(
            parent: animation,
            curve: const Interval(0.0, 0.3, curve: Curves.easeOut),
          ),
        );

        return FadeTransition(opacity: fadeAnimation, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final planState = ref.watch(agentPlanProvider);

    // Listen to agent plan errors and show snackbar
    ref.listen<AgentPlanState>(agentPlanProvider, (previous, next) {
      final error = next.errorMessage;
      if (error != null && error != previous?.errorMessage && mounted) {
        _showSnackBar(error, isError: true);
      }
    });

    return ListenableBuilder(
      listenable: _imageState,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              // Background gradient
              const HomeBackgroundGradient(),
              // Main content wrapped in LiquidGlassLayer
              LiquidGlassLayerWidget(
                settings: const LiquidGlassSettings(
                  thickness: 16,
                  blur: 12,
                  glassColor: Color(0x33FFFFFF),
                  lightIntensity: 1.3,
                  saturation: 1.2,
                ),
                child: SafeArea(
                  bottom: false, // Full bleed at bottom
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),
                        // Header with title, overflow menu, and Test button
                        _buildHeader(context),
                        const SizedBox(height: 32),
                        // "New Project" label
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          child: Text(
                            'NEW PROJECT',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              letterSpacing: 1.5,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Large centered card with "+" icon
                        _buildNewProjectCard(context),
                        const SizedBox(height: 32),
                        // Three circular action buttons
                        _buildActionButtonsRow(context, planState),
                        const SizedBox(height: 44),
                        // Recent Projects section at bottom
                        Padding(
                          padding: const EdgeInsets.only(left: 16.0, right: 16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'RECENT PROJECTS',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  letterSpacing: 1.5,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                        _buildRecentProjects(ref),
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Adobe Spatia',
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w700,
              fontSize: 32,
              color: const Color(0xFFFFFFFF),
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width:50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.settings,
                      color: Color(0xFFFFFFFF),
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewProjectCard(BuildContext context) {
    const cardSize = 290.0; // Fixed size: 290px × 290px

    return Center(
      child: Hero(
        tag: 'new_content_hero',
        child: GestureDetector(
          onTap: _onNewContentTap,
          child: DottedBorder(
            color: Colors.white.withOpacity(0.5),
            strokeWidth: 1.5,
            dashPattern: const [8, 4],
            borderType: BorderType.RRect,
            radius: const Radius.circular(40),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  width: cardSize,
                  height: cardSize,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withOpacity(0.1),
                        Colors.white.withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(40),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: CustomPaint(
                      size: const Size(40, 40),
                      painter: OutlinedPlusIconPainter(isWhite: true),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtonsRow(
    BuildContext context,
    AgentPlanState planState,
  ) {
    final isBusy = planState.isProcessing || planState.hasPlan;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      // Blend group so these two buttons share the same glass layer nicely
      child: LiquidGlassBlendGroupWidget(
        blend: 28,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Camera button
            _buildCircularActionButton(
              context: context,
              icon: CupertinoIcons.camera_fill,
              label: 'Camera',
              onTap: _onCameraTap,
            ),
            // AI Assistant button (center) - triggers animated AI service
            _buildCircularActionButton(
              context: context,
              icon: isBusy ? CupertinoIcons.hourglass : Icons.auto_awesome,
              label: 'AI',
              onTap: isBusy ? null : _navigateToTestScreen,
              isAccent: true,
              buttonKey: _micButtonKey,
              showRipples: _micButtonRipplesActive,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircularActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool isAccent = false,
    GlobalKey? buttonKey,
    bool showRipples = false,
  }) {
    Widget buttonWidget = GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.1),
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Center(
              child: Icon(
                icon,
                color: isAccent
                    ? const Color(0xFF8F4BFF)
                    : const Color(0xFFFFFFFF),
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );

    if (buttonKey != null) {
      buttonWidget = RippleEffect(
        key: buttonKey,
        isAnimating: showRipples,
        rippleColor: isAccent
            ? const Color(0xFF8F4BFF)
            : const Color(0xFFFFFFFF), // Accent or Text color
        maxRadius: 80.0,
        rippleCount: 3,
        duration: const Duration(milliseconds: 1500),
        child: buttonWidget,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        buttonWidget,
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFFFFFFF),
          ),
        ),
      ],
    );
  }
}

class OutlinedPlusIconPainter extends CustomPainter {
  final bool isWhite;

  OutlinedPlusIconPainter({this.isWhite = false});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isWhite ? Colors.white : Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;

    // Draw outer circle
    canvas.drawCircle(center, radius, paint);

    // Draw plus sign
    final plusSize = radius * 0.6;
    final lineWidth = 2.0;
    
    // Horizontal line
    canvas.drawLine(
      Offset(center.dx - plusSize, center.dy),
      Offset(center.dx + plusSize, center.dy),
      paint..strokeWidth = lineWidth,
    );
    
    // Vertical line
    canvas.drawLine(
      Offset(center.dx, center.dy - plusSize),
      Offset(center.dx, center.dy + plusSize),
      paint..strokeWidth = lineWidth,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
