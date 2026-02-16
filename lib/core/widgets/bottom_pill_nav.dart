import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../core/theme/app_theme.dart';
import 'liquid_glass_widget.dart';
import '../../features/home/widgets/ripple_effect.dart';

enum NavTab { spatialEdit, magicTransfer, dragAndDrop, catalogue }

/// ----------------------------
/// BottomPillNav Implementation
/// ----------------------------
class BottomPillNav extends StatefulWidget {
  final NavTab? selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final bool isBasicToolActive;
  final VoidCallback? onMoreToolsTap;

  const BottomPillNav({
    super.key,
    this.selectedTab,
    this.onTabTap,
    this.onSearchTap,
    this.isBasicToolActive = false,
    this.onMoreToolsTap,
  });

  @override
  State<BottomPillNav> createState() => _BottomPillNavState();
}

class _BottomPillNavState extends State<BottomPillNav> {
  NavTab? _ripplingTab;
  bool _isSearchRippling = false;

  @override
  Widget build(BuildContext context) {
    try {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeInOut,
        switchOutCurve: Curves.easeInOut,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.15),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: widget.isBasicToolActive
            ? _buildBasicToolActiveNav(context)
            : _buildFullNav(context),
      );
    } catch (e, stackTrace) {
      debugPrint('❌ [BottomPillNav] Error in build: $e');
      debugPrint('❌ [BottomPillNav] Stack trace: $stackTrace');
      return const SizedBox.shrink();
    }
  }

  Widget _buildBasicToolActiveNav(BuildContext context) {
    return Container(
      key: const ValueKey('basic_tool_active'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          _buildMoreToolsPill(context),
          const Spacer(),
          _buildSearchButton(context),
        ],
      ),
    );
  }

  Widget _buildMoreToolsPill(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    if (colors == null) return const SizedBox.shrink();

    return RippleEffect(
      isAnimating: false,
      rippleColor: colors.accent,
      maxRadius: 40.0,
      rippleCount: 2,
      duration: const Duration(milliseconds: 600),
      child: LiquidGlassWidget(
        variant: LiquidGlassVariant.standard,
        onTap: () {
          _triggerRipple(() => widget.onMoreToolsTap?.call());
        },
        padding: const EdgeInsets.all(12),
        child: Icon(Icons.apps, color: colors.accent, size: 24),
      ),
    );
  }

  Widget _buildFullNav(BuildContext context) {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.only(left: 12, right: 12, bottom: 20, top: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(child: _buildPill(context)),
                const SizedBox(width: 12),
                _buildSearchButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPill(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    if (colors == null) return const SizedBox.shrink();

    final tabs = [
      (NavTab.spatialEdit, 'Spatial Edit', Icons.dashboard_outlined),
      (NavTab.magicTransfer, 'Style Studio', Icons.auto_awesome_outlined),
    ];

    final screenWidth = MediaQuery.of(context).size.width;
    final pillMaxWidth = (screenWidth * 0.76).clamp(300.0, 520.0);
    const double pillHeight = 68.0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: pillMaxWidth),
        child: Container(
          height: pillHeight,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color.fromARGB(156, 61, 11, 61),
                Color.fromARGB(136, 75, 28, 119),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(pillHeight / 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2A1A3F).withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: 0,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: LiquidGlassWidget(
            variant: LiquidGlassVariant.navigationBar,
            height: pillHeight,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: tabs.map((tab) {
                final (tabType, label, iconOutlined) = tab;
                final isRippling = _ripplingTab == tabType;

                // Button with ripple effect
                return Expanded(
                  child: RippleEffect(
                    isAnimating: isRippling,
                    rippleColor: Colors.white.withOpacity(0.3),
                    maxRadius: 60.0,
                    rippleCount: 2,
                    duration: const Duration(milliseconds: 500),
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _ripplingTab = tabType;
                        });
                        widget.onTabTap?.call(tabType);
                        // Stop ripple after animation
                        Future.delayed(const Duration(milliseconds: 500), () {
                          if (mounted) {
                            setState(() {
                              _ripplingTab = null;
                            });
                          }
                        });
                      },
                      behavior: HitTestBehavior.translucent,
                      child: Container(
                        height: pillHeight,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              iconOutlined,
                              color: Colors.white.withOpacity(1.0),
                              size: 24,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: TextStyle(
                                color: Colors.white.withOpacity(1.0),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchButton(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    if (colors == null) return const SizedBox.shrink();

    const double buttonSize = 68.0;
    const double borderWidth = 2.0;

    return RippleEffect(
      isAnimating: _isSearchRippling,
      rippleColor: Colors.white.withOpacity(0.3),
      maxRadius: 50.0,
      rippleCount: 2,
      duration: const Duration(milliseconds: 500),
      child: Container(
        width: buttonSize,
        height: buttonSize,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color.fromARGB(50, 255, 192, 203), // Pinkish - brighter
              Color.fromARGB(220, 255, 255, 255), // Whitish - brighter
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(buttonSize / 2),
        ),
        padding: EdgeInsets.all(borderWidth),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color.fromARGB(255, 85, 25, 95), // Brighter purple
                Color.fromARGB(255, 105, 45, 145), // Brighter purple
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(
              (buttonSize - borderWidth * 2) / 2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2A1A3F).withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: 0,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: LiquidGlassWidget(
            variant: LiquidGlassVariant.navigationBar,
            width: buttonSize - borderWidth * 2,
            height: buttonSize - borderWidth * 2,
            customBorderRadius: (buttonSize - borderWidth * 2) / 2,
            onTap: () {
              setState(() {
                _isSearchRippling = true;
              });
              widget.onSearchTap?.call();
              // Stop ripple after animation
              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted) {
                  setState(() {
                    _isSearchRippling = false;
                  });
                }
              });
            },
            child: Center(
              child: Icon(
                Icons.auto_awesome,
                color: Colors.white.withOpacity(1.0),
                size: 26,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _triggerRipple(VoidCallback? callback) {
    callback?.call();
  }
}
