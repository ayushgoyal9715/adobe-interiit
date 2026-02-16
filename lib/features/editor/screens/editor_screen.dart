// Assumptions:
// - Large image preview at top with white background and drop shadow
// - Row of basic feature buttons below image
// - Bottom pill navigation
// - When a basic feature is tapped:
//   - Bottom nav compresses to left side
//   - Slider panel appears above feature row
//   - Tapping the same feature again collapses the UI
// - Toolbar with back button (top-left) and action button (top-right)
// - Image uses placeholder.jpg from assets

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/models/image_state.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/widgets/toolbar_button.dart';
import '../../../core/widgets/image_display.dart';
import '../../../core/widgets/lottie_loading_widget.dart';
import '../../../core/services/share_service.dart';
import '../../home/screens/video_test_screen.dart';
import '../../magic_transfer/screens/magic_transfer_screen.dart';
import '../../spatial/screens/spatial_screen.dart';
import '../../drag_and_drop/screens/drag_and_drop_screen.dart';
import '../../catalogue/screens/catalogue_screen.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  NavTab? _selectedTab;
  final ImageState _imageState = ImageState();
  final ShareService _shareService = ShareService();

  void _onTabTap(NavTab? tab) {
    setState(() {
      // Toggle: if clicking the same tab, deselect it (go back to blank)
      if (_selectedTab == tab) {
        _selectedTab = null;
      } else {
        _selectedTab = tab;
      }
    });
  }

  void _navigateToAgenticMode() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const VideoTestScreen(),
        transitionDuration: const Duration(milliseconds: 800),
        reverseTransitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
            CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
            ),
          );
          return FadeTransition(opacity: fadeAnimation, child: child);
        },
      ),
    );
  }

  Future<void> _shareImage() async {
    try {
      // Get the current image (processed or original)
      final imageToShare =
          _imageState.processedImage ?? _imageState.selectedImage;

      if (imageToShare == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No image to share'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      await _shareService.shareImage(
        imageToShare,
        text: 'Created with Adobe Spatia',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to share: ${e.toString()}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Widget _buildShareButton(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    if (colors == null) return const SizedBox.shrink();

    final imageToShare =
        _imageState.processedImage ?? _imageState.selectedImage;
    final hasImage = imageToShare != null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: hasImage ? _shareImage : null,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color.fromARGB(255, 0, 0, 0), // Black
                Color.fromARGB(112, 49, 6, 96), // Purple
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: const Color.fromARGB(255, 23, 6, 48).withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: 0,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            CupertinoIcons.share,
            color: hasImage ? Colors.white : Colors.white.withOpacity(0.5),
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildBlankEditorScreen(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return SafeArea(
      child: Column(
        children: [
          // Toolbar - back button and share button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ToolbarButton(
                  icon: Icons.arrow_back,
                  onTap: () {
                    Navigator.pop(context);
                    _imageState.clearSelectedImage();
                  },
                ),
                _buildShareButton(context),
              ],
            ),
          ),
          // Blank canvas area
          Expanded(
            child: Center(
              child: Hero(
                tag: 'editor_image_hero',
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.whiteBackground,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ImageDisplay(
                          imageFile: _imageState.selectedImage,
                          assetPath: _imageState.selectedImage == null
                              ? 'assets/placeholder.jpg'
                              : null,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    // Loading overlay when resizing
                    if (_imageState.isResizing)
                      Container(
                        margin: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const LottieLoadingWidget(
                                width: 80,
                                height: 80,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Processing image...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom navigation - sparkles button triggers AI mode
          BottomPillNav(
            selectedTab: _selectedTab,
            onTabTap: _onTabTap,
            onSearchTap: _navigateToAgenticMode,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return ListenableBuilder(
      listenable: _imageState,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: colors.background,
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeIn,
            switchOutCurve: Curves.easeOut,
            transitionBuilder: (child, animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: _selectedTab == null
                ? Container(
                    key: const ValueKey('blank_editor'),
                    child: _buildBlankEditorScreen(context),
                  )
                : _selectedTab == NavTab.magicTransfer
                ? MagicTransferScreen(
                    key: const ValueKey('magic_transfer'),
                    selectedTab: _selectedTab!,
                    imageState: _imageState,
                    onTabTap: (tab) => _onTabTap(tab != null ? tab : null),
                    onBack: () {
                      setState(() {
                        _selectedTab = null;
                      });
                    },
                  )
                : _selectedTab == NavTab.spatialEdit
                ? SpatialScreen(
                    key: const ValueKey('spatial_edit'),
                    selectedTab: _selectedTab!,
                    imageState: _imageState,
                    onTabTap: (tab) => _onTabTap(tab != null ? tab : null),
                    onBack: () {
                      setState(() {
                        _selectedTab = null;
                      });
                    },
                  )
                : _selectedTab == NavTab.dragAndDrop
                ? DragAndDropScreen(
                    key: const ValueKey('drag_and_drop'),
                    selectedTab: _selectedTab!,
                    imageState: _imageState,
                    onTabTap: (tab) => _onTabTap(tab != null ? tab : null),
                    onBack: () {
                      setState(() {
                        _selectedTab = null;
                      });
                    },
                  )
                : _selectedTab == NavTab.catalogue
                ? CatalogueScreen(
                    key: const ValueKey('catalogue'),
                    selectedTab: _selectedTab!,
                    imageState: _imageState,
                    onTabTap: (tab) => _onTabTap(tab != null ? tab : null),
                    onBack: () {
                      setState(() {
                        _selectedTab = null;
                      });
                    },
                  )
                : Container(
                    key: ValueKey('other_${_selectedTab}'),
                    child: _buildBlankEditorScreen(context),
                  ),
          ),
        );
      },
    );
  }
}
