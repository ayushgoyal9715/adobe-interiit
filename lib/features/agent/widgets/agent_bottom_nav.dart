// Agent mode bottom navigation bar
// Shows back and next arrows for navigating between steps

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/liquid_glass_widget.dart';
import '../providers/agent_plan_provider.dart';
import '../services/agent_tools_registry.dart';

class AgentBottomNav extends ConsumerWidget {
  final VoidCallback? onNext;
  final VoidCallback? onBack;
  final bool isBusy;

  const AgentBottomNav({
    super.key,
    this.onNext,
    this.onBack,
    this.isBusy = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planState = ref.watch(agentPlanProvider);
    final isFirstStep = planState.currentStepIndex == 0;
    final isLastStep = planState.isLastStep;

    // Get current step's feature name
    String featureName = 'Agent Mode';
    final currentStep = planState.currentStep;
    if (currentStep != null) {
      final tool = AgentToolsRegistry.instance.lookup(currentStep.toolId);
      featureName = tool?.displayName ?? currentStep.toolId;
    }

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
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF1A1A1F), // Darker at edges
                    Color(0xFF2A1A3F), // Lighter in center
                    Color(0xFF1A1A1F), // Darker at edges
                  ],
                  stops: [0.0, 0.5, 1.0],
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
                    // Back Button (left arrow)
                    GestureDetector(
                      onTap: isFirstStep || isBusy ? null : onBack,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        child: Icon(
                          CupertinoIcons.arrow_left,
                          color: (isFirstStep || isBusy)
                              ? const Color(0xFFFFFFFF).withValues(alpha: 0.4)
                              : const Color(0xFFFFFFFF),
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
                    // Next Button (right arrow or checkmark on last step)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: isBusy
                            ? null
                            : () {
                                debugPrint('[AgentBottomNav] ⚡ Next button tapped');
                                debugPrint('[AgentBottomNav] isLastStep: $isLastStep, isBusy: $isBusy');
                                debugPrint('[AgentBottomNav] onNext callback: ${onNext != null ? "EXISTS" : "NULL!!!"}');
                                if (onNext != null) {
                                  try {
                                    debugPrint('[AgentBottomNav] Calling onNext callback...');
                                    onNext!();
                                    debugPrint('[AgentBottomNav] onNext callback completed');
                                  } catch (e, stack) {
                                    debugPrint('[AgentBottomNav] ERROR calling onNext: $e');
                                    debugPrint('[AgentBottomNav] Stack: $stack');
                                  }
                                } else {
                                  debugPrint('[AgentBottomNav] ❌ ERROR: onNext callback is null!');
                                }
                              },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          child: Icon(
                            isLastStep ? CupertinoIcons.check_mark : CupertinoIcons.arrow_right,
                            color: isBusy
                                ? const Color(0xFFFFFFFF).withValues(alpha: 0.4)
                                : const Color(0xFFFFFFFF),
                            size: 20,
                          ),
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

