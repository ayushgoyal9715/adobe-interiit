/// Feature Action Bar - Shows Save/Cancel buttons with feature name
/// Replaces bottom navbar when a feature is active

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../../core/widgets/liquid_glass_widget.dart';

class FeatureActionBar extends StatelessWidget {
  final String featureName;
  final VoidCallback onSave;
  final VoidCallback onCancel;
  final bool hasUnsavedChanges;
  final bool isSaveEnabled;

  const FeatureActionBar({
    super.key,
    required this.featureName,
    required this.onSave,
    required this.onCancel,
    this.hasUnsavedChanges = false,
    this.isSaveEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 12, right: 12, bottom: 20, top: 6),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF1A1A1F), // Darker at edges
                    const Color(0xFF2A1A3F), // Lighter in center
                    const Color(0xFF1A1A1F), // Darker at edges
                  ],
                  stops: const [0.0, 0.5, 1.0],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              child: LiquidGlassWidget(
                variant: LiquidGlassVariant.navigationBar,
                customBorderRadius: 100,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Cancel Button (X icon)
                    GestureDetector(
                      onTap: onCancel,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        child: const Icon(
                          CupertinoIcons.xmark,
                          color: Color(0xFFFFFFFF),
                          size: 20,
                        ),
                      ),
                    ),
                    // Feature Name (Center)
                    Expanded(
                      child: Center(
                        child: Text(
                          featureName,
                          style: const TextStyle(
                            color: Color(0xFFFFFFFF),
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    // Save Button (Checkmark icon)
                    GestureDetector(
                      onTap: (isSaveEnabled && hasUnsavedChanges) ? onSave : null,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        child: Icon(
                          CupertinoIcons.checkmark,
                          color: (isSaveEnabled && hasUnsavedChanges)
                              ? const Color(0xFFFFFFFF)
                              : const Color(0xFFFFFFFF).withOpacity(0.4),
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
