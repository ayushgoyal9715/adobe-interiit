import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/agent_plan_provider.dart';

class AgentNextButton extends ConsumerWidget {
  const AgentNextButton({
    super.key,
    this.onNext,
    this.onSkip,
    this.isBusy = false,
  });

  final VoidCallback? onNext;
  final VoidCallback? onSkip;
  final bool isBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planState = ref.watch(agentPlanProvider);
    final colors = Theme.of(context).extension<AppColors>();
    final isLastStep = planState.isLastStep;
    final label = isLastStep ? 'Finish Plan' : 'Next Step';

    return Row(
      children: [
        if (onSkip != null && !isLastStep)
          TextButton(
            onPressed: isBusy ? null : onSkip,
            child: const Text('Skip'),
          ),
        const Spacer(),
        FilledButton(
          onPressed: isBusy ? null : onNext,
          style: FilledButton.styleFrom(
            backgroundColor: colors?.accent,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          child: isBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label),
                    const SizedBox(width: 8),
                    Icon(
                      isLastStep ? Icons.flag : Icons.arrow_forward,
                      size: 18,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

