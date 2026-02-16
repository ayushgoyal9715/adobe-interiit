// Text prompt input widget for Scene mode

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class ScenePromptInput extends StatefulWidget {
  final TextEditingController controller;
  final bool enabled;
  final bool maskingEnabled;
  final Function(bool) onMaskingToggled;
  final VoidCallback onConfirm;

  const ScenePromptInput({
    super.key,
    required this.controller,
    required this.enabled,
    required this.maskingEnabled,
    required this.onMaskingToggled,
    required this.onConfirm,
  });

  @override
  State<ScenePromptInput> createState() => _ScenePromptInputState();
}

class _ScenePromptInputState extends State<ScenePromptInput> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final screenWidth = MediaQuery.of(context).size.width;
    final hasText = widget.controller.text.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: colors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.muted.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: screenWidth * 0.025,
      ),
      child: Row(
        children: [
          // Text input field
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: TextField(
                controller: widget.controller,
                enabled: widget.enabled,
                decoration: InputDecoration(
                  hintText: 'Enter scene description',
                  hintStyle: TextStyle(
                    color: const Color(0xFF9A9AA8), // Brighter hint text for better visibility
                    fontSize: screenWidth * 0.035,
                    decoration: TextDecoration.none,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.02,
                    vertical: screenWidth * 0.03,
                  ),
                ),
                style: TextStyle(
                  color: const Color(0xFFFFFFFF), // White text for better visibility
                  fontSize: screenWidth * 0.035,
                  decoration: TextDecoration.none,
                ),
                maxLines: 1,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          SizedBox(width: screenWidth * 0.02),
          // Send button (paper airplane icon)
          GestureDetector(
            onTap: widget.enabled && hasText ? widget.onConfirm : null,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (widget.enabled && hasText)
                    ? colors.accent
                    : const Color(0xFF4A4A54).withValues(alpha: 0.5), // Brighter disabled state
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.send,
                color: (widget.enabled && hasText)
                    ? Colors.white
                    : const Color(0xFF9A9AA8), // Brighter disabled icon
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
