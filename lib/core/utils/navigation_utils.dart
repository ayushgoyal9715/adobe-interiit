// Unified navigation utilities
// Reduces duplication across the codebase

import 'package:flutter/material.dart';
import '../../features/editor/screens/editor_screen.dart';

/// Navigates to a screen using MaterialPageRoute
void navigateToScreen(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
}

/// Navigates to the editor screen
void navigateToEditor(BuildContext context) {
  navigateToScreen(context, const EditorScreen());
}

/// Replaces current screen with a new screen
void replaceScreen(BuildContext context, Widget screen) {
  Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (context) => screen),
  );
}

/// Pops the current screen
void popScreen(BuildContext context) {
  Navigator.pop(context);
}
