// Common editor header widget
// Used by both Magic Transfer and Spatial Edit screens
// - Back button on left
// - Undo/Redo buttons in center (no background, just icons)
// - Save button on right

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../theme/app_theme.dart';
import '../../models/image_state.dart';
import '../../utils/snackbar_utils.dart';

class EditorHeader extends StatefulWidget {
  final ImageState imageState;
  final VoidCallback? onBack;
  final VoidCallback? onSave;
  final VoidCallback? onSaveToGallery; // Callback for saving to gallery
  final bool isSaveEnabled;
  final bool isAgentMode; // Whether in agent mode
  final VoidCallback? onExitAgentMode; // Callback to exit agent mode
  final VoidCallback? onExitAgentModeWithReset; // Callback to exit agent mode with image reset
  final Widget? rightActions; // Additional actions to display on the right

  const EditorHeader({
    super.key,
    required this.imageState,
    this.onBack,
    this.onSave,
    this.onSaveToGallery,
    this.isSaveEnabled = true,
    this.isAgentMode = false,
    this.onExitAgentMode,
    this.onExitAgentModeWithReset,
    this.rightActions,
  });

  @override
  State<EditorHeader> createState() => _EditorHeaderState();
}

class _EditorHeaderState extends State<EditorHeader> {
  DateTime? _lastTapTime;
  Timer? _doubleTapTimer;

  @override
  void dispose() {
    _doubleTapTimer?.cancel();
    super.dispose();
  }

  void _handleBackButtonTap(BuildContext context) {
    if (widget.isAgentMode) {
      // In agent mode, handle double-click detection
      final now = DateTime.now();
      
      if (_lastTapTime != null &&
          now.difference(_lastTapTime!) < const Duration(milliseconds: 300)) {
        // Double tap detected - exit with reset
        _doubleTapTimer?.cancel();
        _lastTapTime = null;
        if (widget.onExitAgentModeWithReset != null) {
          widget.onExitAgentModeWithReset!();
        }
      } else {
        // Single tap - show snackbar and set timer
        _lastTapTime = now;
        SnackbarUtils.showInfo(
          context,
          'Double click to exit agentic mode',
          duration: const Duration(seconds: 2),
        );
        
        // Cancel previous timer if exists
        _doubleTapTimer?.cancel();
        
        // Set timer to reset after 300ms
        _doubleTapTimer = Timer(const Duration(milliseconds: 300), () {
          _lastTapTime = null;
        });
      }
    } else {
      // Normal back behavior
      if (widget.onBack != null) {
        widget.onBack!();
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Back button
          _buildBackButton(context, colors),
          // Center: Undo and Redo buttons (no background)
          _buildUndoRedoButtons(context, colors),
          // Right: Additional actions (if any) and Save button
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.rightActions != null) ...[
                widget.rightActions!,
                const SizedBox(width: 8),
              ],
              _buildSaveButton(context, colors),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context, AppColors colors) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleBackButtonTap(context),
        borderRadius: BorderRadius.circular(20),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Icon(CupertinoIcons.arrow_left, color: colors.text, size: 24),
        ),
      ),
    );
  }

  Widget _buildUndoRedoButtons(BuildContext context, AppColors colors) {
    return ListenableBuilder(
      listenable: widget.imageState,
      builder: (context, _) {
        final canUndo = widget.imageState.canUndo;
        final canRedo = widget.imageState.canRedo;

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: canUndo ? () => widget.imageState.undo() : null,
                borderRadius: BorderRadius.circular(20),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Icon(
                    Icons.undo,
                    color: canUndo
                        ? colors.text
                        : colors.muted.withValues(alpha: 0.3),
                    size: 24,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: canRedo ? () => widget.imageState.redo() : null,
                borderRadius: BorderRadius.circular(20),
                splashColor: Colors.transparent,
                highlightColor: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Icon(
                    Icons.redo,
                    color: canRedo
                        ? colors.text
                        : colors.muted.withValues(alpha: 0.3),
                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSaveButton(BuildContext context, AppColors colors) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.isSaveEnabled
            ? () {
                // Call onSave first (for feature state saving)
                widget.onSave?.call();
                // Then call onSaveToGallery if provided (saves directly to gallery)
                widget.onSaveToGallery?.call();
              }
            : null,
        borderRadius: BorderRadius.circular(20),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color.fromARGB(255, 0, 0, 0), // Light blue
                Color.fromARGB(112, 49, 6, 96), // Orange-red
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
            Icons.save,
            color: widget.isSaveEnabled ? Colors.white : Colors.white.withOpacity(0.5),
            size: 24,
          ),
        ),
      ),
    );
  }
}
