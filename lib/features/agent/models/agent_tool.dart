import 'package:flutter/widgets.dart';

/// Context passed into tool builders whenever the agent opens a screen.
class AgentScreenConfig {
  const AgentScreenConfig({
    required this.toolId,
    required this.params,
    required this.isAgentMode,
    this.onNext,
    this.onSkip,
    this.onPrevious,
    this.onCancel,
    this.onExitAgentMode,
    this.onExitAgentModeWithReset,
  });

  final String toolId;
  final Map<String, dynamic> params;
  final bool isAgentMode;
  final VoidCallback? onNext;
  final VoidCallback? onSkip;
  final VoidCallback? onPrevious;
  final VoidCallback? onCancel;
  final VoidCallback? onExitAgentMode;
  final VoidCallback? onExitAgentModeWithReset;
}

/// Encapsulates a single editing capability that can be referenced by the agent.
class AgentTool {
  const AgentTool({
    required this.id,
    required this.displayName,
    required this.description,
    required this.buildScreen,
    required this.toCatalogEntry,
    this.paramValidator,
  });

  /// Identifier that Gemini uses when constructing plans.
  final String id;

  /// Human-friendly label rendered in the UI (e.g. stepper).
  final String displayName;

  /// Description shared with Gemini to explain what the tool can do.
  final String description;

  /// Optional hook to sanitize or fill defaults for tool parameters.
  /// Returns a cleaned params map that will be passed to the UI.
  final Map<String, dynamic> Function(Map<String, dynamic> params)?
      paramValidator;

  /// Builder that returns the correct editing screen for this tool.
  final Widget Function(
    BuildContext context,
    AgentScreenConfig config,
  ) buildScreen;

  /// Generates a rich JSON-serializable description for Gemini with modes and parameters.
  final Map<String, dynamic> Function() toCatalogEntry;
}

