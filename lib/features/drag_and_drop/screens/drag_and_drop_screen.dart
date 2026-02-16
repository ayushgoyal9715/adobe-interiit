import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bottom_pill_nav.dart';
import '../../../core/models/image_state.dart';
import '../../agent/widgets/agent_bottom_nav.dart';
import '../../agent/widgets/agent_plan_stepper.dart';

class DragAndDropScreen extends StatefulWidget {
  final NavTab selectedTab;
  final Function(NavTab?)? onTabTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onBack;
  final ImageState imageState;
  final bool isAgentMode;
  final Map<String, dynamic>? agentStepParams;
  final String? agentToolId;
  final VoidCallback? onAgentNext;
  final VoidCallback? onAgentSkip;
  final VoidCallback? onAgentPrevious;

  const DragAndDropScreen({
    super.key,
    required this.selectedTab,
    required this.imageState,
    this.onTabTap,
    this.onSearchTap,
    this.onBack,
    this.isAgentMode = false,
    this.agentStepParams,
    this.agentToolId,
    this.onAgentNext,
    this.onAgentSkip,
    this.onAgentPrevious,
  });

  @override
  State<DragAndDropScreen> createState() => _DragAndDropScreenState();
}

class _DragAndDropScreenState extends State<DragAndDropScreen> {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final agentTitle = widget.agentStepParams?['title'] as String?;
    final agentDescription = widget.agentStepParams?['instructions'] as String?;

    return SafeArea(
      child: Column(
        children: [
          // Agent plan stepper at the very top (only in agent mode after planning)
          if (widget.isAgentMode)
            const AgentPlanStepper(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            ),
          // Header - back button exits agent mode, or regular back for non-agent
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Left: Back button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onBack,
                    borderRadius: BorderRadius.circular(12),
                    splashColor: Colors.transparent,
                    highlightColor: Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.all(6.0),
                      child: Icon(
                        Icons.arrow_back,
                        color: colors.text,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                // Center: Title
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(
                      'Drag and Drop',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.text,
                            fontSize: 16,
                          ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                    ),
                  ),
                ),
                // Right: Spacer to balance layout
                const SizedBox(width: 32),
              ],
            ),
          ),
          // Main content area
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.open_with,
                      size: 64,
                      color: colors.muted,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      widget.isAgentMode
                          ? (agentTitle ?? 'Agent Step')
                          : 'Feature Coming Soon',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: colors.text,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.isAgentMode
                          ? (agentDescription ??
                              'Follow the instructions to move or reposition elements.')
                          : 'This feature is under development.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colors.muted,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom navigation
          if (widget.isAgentMode)
            AgentBottomNav(
              onNext: widget.onAgentNext,
              onBack: widget.onAgentPrevious,
              isBusy: false,
            )
          else
            BottomPillNav(
              selectedTab: widget.selectedTab,
              onTabTap: widget.onTabTap,
              onSearchTap: widget.onSearchTap,
            ),
        ],
      ),
    );
  }
}
