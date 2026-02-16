// Agent mode header widget
// - Feature name on left
// - More options icon on right

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import '../../theme/app_theme.dart';
import '../../../features/agent/services/agent_tools_registry.dart';

class AgentHeader extends StatelessWidget {
  final String? toolId;
  final VoidCallback? onMoreOptions;

  const AgentHeader({
    super.key,
    this.toolId,
    this.onMoreOptions,
  });

  String _getFeatureName() {
    if (toolId == null) return 'Agent Mode';
    final tool = AgentToolsRegistry.instance.lookup(toolId!);
    return tool?.displayName ?? _formatToolId(toolId!);
  }

  String _formatToolId(String id) {
    // Convert 'remove' -> 'Remove', 'relight' -> 'Relight', etc.
    if (id.isEmpty) return id;
    return id[0].toUpperCase() + id.substring(1);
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
          // Feature name on left
          Expanded(
            child: Text(
              _getFeatureName(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.text,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                  ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // More options icon on right
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onMoreOptions,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Icon(
                  CupertinoIcons.ellipsis,
                  color: colors.text,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

