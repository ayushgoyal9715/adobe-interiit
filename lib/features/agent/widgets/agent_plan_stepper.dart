import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/agent_plan_provider.dart';

class AgentPlanStepper extends ConsumerWidget {
  const AgentPlanStepper({super.key, this.padding});

  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planState = ref.watch(agentPlanProvider);
    final plan = planState.plan;
    if (plan == null) {
      return const SizedBox.shrink();
    }

    final steps = plan.steps;

    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < steps.length; i++)
              _StepChip(
                label: steps[i].toolId,
                isActive: i == planState.currentStepIndex,
                isCompleted: i < planState.currentStepIndex,
              ),
          ],
        ),
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.label,
    required this.isActive,
    required this.isCompleted,
  });

  final String label;
  final bool isActive;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    final accentColor = colors?.accent ?? Theme.of(context).colorScheme.primary;
    final inactiveColor = const Color(0xFF2C2C2C); // Dark Grey
    final glowingShadow = BoxShadow(
      color: accentColor.withOpacity(0.6),
      blurRadius: 12,
      spreadRadius: 2,
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(right: 8),
      padding: EdgeInsets.symmetric(
        horizontal: isActive ? 16 : 12,
        vertical: isActive ? 10 : 6,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: isActive
            ? AppTheme.purpleGradient
            : null,
        color: isActive ? null : inactiveColor,
        border: Border.all(
          color: isActive ? accentColor : Colors.transparent,
          width: isActive ? 1.5 : 0,
        ),
        boxShadow: isActive ? [glowingShadow] : [],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isCompleted)
            Icon(
              Icons.check_circle,
              size: isActive ? 18 : 16,
              color: isActive ? Colors.white : Colors.white54,
            )
          else if (isActive)
            Icon(
              Icons.play_circle_fill,
              size: 18,
              color: Colors.white,
            )
          else
            Icon(
              Icons.circle_outlined,
              size: 16,
              color: Colors.white54,
            ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: isActive ? Colors.white : Colors.white54,
                  letterSpacing: 0.3,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  fontSize: isActive ? 13 : 12,
                  decoration: TextDecoration.none,
                ),
          ),
        ],
      ),
    );
  }
}

