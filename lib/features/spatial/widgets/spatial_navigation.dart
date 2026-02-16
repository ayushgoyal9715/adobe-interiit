// Spatial navigation widget
// Handles expanding pill nav, mode pills, and search button

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import 'spatial_mode_nav.dart';

class SpatialNavigation extends StatelessWidget {
  final NavTab selectedTab;
  final SpatialMode currentMode;
  final bool isPillNavExpanded;
  final Function(NavTab?) onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback onStarTap;
  final Function(SpatialMode) onModeChanged;

  const SpatialNavigation({
    super.key,
    required this.selectedTab,
    required this.currentMode,
    required this.isPillNavExpanded,
    required this.onTabTap,
    this.onSearchTap,
    required this.onStarTap,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Base mode navigation (always maintains space)
          IgnorePointer(
            ignoring: isPillNavExpanded,
            child: AnimatedOpacity(
              opacity: isPillNavExpanded ? 0 : 1,
              duration: const Duration(milliseconds: 300),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Star button (always visible, morphs when expanded)
                  _buildExpandingStarButton(context, colors),
                  // Mode switcher pills
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A1A),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: colors.muted.withValues(alpha: 0.15),
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: _buildModePill(
                              context,
                              'Lighting',
                              SpatialMode.lighting,
                              colors,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _buildModePill(
                              context,
                              'Remove',
                              SpatialMode.remove,
                              colors,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: _buildModePill(
                              context,
                              'Move',
                              SpatialMode.move,
                              colors,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Search button
                  _buildSearchButton(context, colors),
                ],
              ),
            ),
          ),
          // Expanding pill nav overlay (only when expanded)
          if (isPillNavExpanded) _buildExpandingPillNav(context, colors),
        ],
      ),
    );
  }

  Widget _buildExpandingStarButton(BuildContext context, AppColors colors) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onStarTap,
        borderRadius: BorderRadius.circular(25),
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: colors.accent,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.star,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildExpandingPillNav(BuildContext context, AppColors colors) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Star button that expands into pill
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(
              minWidth: 200,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.muted.withValues(alpha: 0.15),
                width: 0.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            child: _buildPillNavContent(context, colors),
          ),
        ),
        const SizedBox(width: 14),
        // Search button
        _buildSearchButton(context, colors),
      ],
    );
  }

  Widget _buildPillNavContent(BuildContext context, AppColors colors) {
    final tabs = [
      (NavTab.spatialEdit, 'Spatial Edit', Icons.star_outline, Icons.star),
      (NavTab.magicTransfer, 'Magic Transfer', Icons.circle_outlined, Icons.circle),
      (NavTab.catalogue, 'Catalogue', Icons.grid_view_outlined, Icons.grid_view),
    ];

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: tabs.map((tab) {
        final (tabType, label, iconOutlined, iconFilled) = tab;
        final isSelected = selectedTab == tabType;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => onTabTap(tabType),
            borderRadius: BorderRadius.circular(24),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF2C2C2E)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, animation) {
                        return ScaleTransition(
                          scale: animation,
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        );
                      },
                      child: tabType == NavTab.magicTransfer
                          ? Container(
                              key: ValueKey('magic_${isSelected}'),
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected
                                    ? colors.accent
                                    : Colors.transparent,
                                border: Border.all(
                                  color: isSelected
                                      ? colors.accent
                                      : colors.muted,
                                  width: isSelected ? 0 : 1.5,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: colors.accent.withValues(alpha: 0.4),
                                          blurRadius: 6,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                              ),
                            )
                          : Icon(
                              isSelected ? iconFilled : iconOutlined,
                              key: ValueKey('${tabType}_${isSelected}'),
                              color: isSelected ? colors.accent : colors.muted,
                              size: 20,
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: isSelected ? colors.accent : colors.muted,
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w400,
                          letterSpacing: 0.2,
                          decoration: TextDecoration.none,
                        ) ??
                        const TextStyle(decoration: TextDecoration.none),
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSearchButton(BuildContext context, AppColors colors) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onSearchTap,
        borderRadius: BorderRadius.circular(25),
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            shape: BoxShape.circle,
            border: Border.all(
              color: colors.muted.withValues(alpha: 0.15),
              width: 0.5,
            ),
          ),
          child: Icon(
            Icons.search,
            color: colors.muted,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildModePill(
    BuildContext context,
    String label,
    SpatialMode mode,
    AppColors colors,
  ) {
    final isSelected = currentMode == mode;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onModeChanged(mode),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          constraints: const BoxConstraints(
            minHeight: 42,
            maxHeight: 42,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                mode == SpatialMode.move
                    ? Icons.open_with
                    : mode == SpatialMode.remove
                        ? Icons.delete_outline
                        : Icons.star,
                size: 18,
                color: isSelected ? colors.accent : Colors.white,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: isSelected ? colors.accent : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

