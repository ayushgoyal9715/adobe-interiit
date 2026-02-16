import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/snackbar_utils.dart';
import '../mapping/screens/image_mapping_screen.dart';
import 'widgets/creative_fab.dart';
import 'widgets/home_action_button.dart';
import 'widgets/recent_activity_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  void _showComingSoon(BuildContext context, String label) {
    SnackbarUtils.showInfo(context, '$label coming soon!');
  }

  Future<void> _pickImageAndOpenEditor(BuildContext context) async {
    if (_isPicking) return;
    setState(() => _isPicking = true);
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
      if (!mounted) return;
      if (pickedFile == null) {
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ImageMappingScreen(imageFile: File(pickedFile.path)),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      SnackbarUtils.showError(context, 'Unable to open gallery: $error');
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  List<HomeActionData> _buildActions(BuildContext context) {
    return [
      HomeActionData(
        icon: Icons.photo_library_outlined,
        label: _isPicking ? 'Opening...' : 'Select image',
        onTap: () => _pickImageAndOpenEditor(context),
      ),
      HomeActionData(
        icon: Icons.description_outlined,
        label: 'New blank canvas',
        onTap: () => _showComingSoon(context, 'Blank canvas'),
      ),
      HomeActionData(
        icon: Icons.auto_awesome,
        label: 'Generate an image',
        onTap: () => _showComingSoon(context, 'AI Generation'),
      ),
      HomeActionData(
        icon: Icons.storefront_outlined,
        label: 'From Adobe stock',
        onTap: () => _showComingSoon(context, 'Adobe Stock'),
      ),
    ];
  }

  List<RecentActivityData> _buildRecentItems() {
    return const [
      RecentActivityData(title: 'Mood board'),
      RecentActivityData(title: 'Poster concept'),
      RecentActivityData(title: 'Social po'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions(context);
    final recentItems = _buildRecentItems();

    return Scaffold(
      backgroundColor: AppTheme.background,
      floatingActionButton: const CreativeFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    _buildQuickStart(actions),
                    const SizedBox(height: 40),
                    Text(
                      'Recent Activity',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 130,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: recentItems.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 16),
                        itemBuilder: (context, index) =>
                            RecentActivityCard(data: recentItems[index]),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 72),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStart(List<HomeActionData> actions) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Wrap(
          alignment: WrapAlignment.spaceEvenly,
          spacing: 8,
          runSpacing: 16,
          children: actions
              .map((action) => HomeActionButton(data: action))
              .toList(growable: false),
        ),
      ),
    );
  }
}

