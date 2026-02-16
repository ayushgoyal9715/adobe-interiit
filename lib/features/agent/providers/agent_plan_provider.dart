import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/agent_plan.dart';
import '../models/agent_step.dart';

final agentPlanProvider =
    NotifierProvider<AgentPlanNotifier, AgentPlanState>(AgentPlanNotifier.new);

class AgentPlanNotifier extends Notifier<AgentPlanState> {
  @override
  AgentPlanState build() => const AgentPlanState();

  void setPlan(AgentPlan plan) {
    state = AgentPlanState(plan: plan, currentStepIndex: 0);
  }

  void clearPlan() {
    state = const AgentPlanState();
  }

  void setError(String? message) {
    state = state.copyWith(errorMessage: message);
  }

  void setProcessing(bool isProcessing) {
    state = state.copyWith(isProcessing: isProcessing);
  }

  /// Moves to the next step if possible. Returns true when a new step is active.
  bool goToNextStep() {
    final plan = state.plan;
    if (plan == null) return false;
    final nextIndex = state.currentStepIndex + 1;
    if (nextIndex >= plan.steps.length) {
      return false;
    }
    state = state.copyWith(currentStepIndex: nextIndex);
    return true;
  }

  /// Allows the orchestrator to jump directly to a step index.
  void goToStep(int index) {
    final plan = state.plan;
    if (plan == null) return;
    if (index < 0 || index >= plan.steps.length) return;
    state = state.copyWith(currentStepIndex: index);
  }

  /// Moves to the previous step if possible. Returns true when a previous step is active.
  bool goToPreviousStep() {
    final plan = state.plan;
    if (plan == null) return false;
    final prevIndex = state.currentStepIndex - 1;
    if (prevIndex < 0) {
      return false;
    }
    state = state.copyWith(currentStepIndex: prevIndex);
    return true;
  }
}

class AgentPlanState {
  const AgentPlanState({
    this.plan,
    this.currentStepIndex = 0,
    this.isProcessing = false,
    this.errorMessage,
  });

  final AgentPlan? plan;
  final int currentStepIndex;
  final bool isProcessing;
  final String? errorMessage;

  AgentStep? get currentStep {
    final plan = this.plan;
    if (plan == null || plan.steps.isEmpty) return null;
    if (currentStepIndex < 0 || currentStepIndex >= plan.steps.length) {
      return null;
    }
    return plan.steps[currentStepIndex];
  }

  bool get hasPlan => plan != null;

  bool get isLastStep {
    final plan = this.plan;
    if (plan == null || plan.steps.isEmpty) return true;
    return currentStepIndex >= plan.steps.length - 1;
  }

  double get progress {
    final plan = this.plan;
    if (plan == null || plan.steps.isEmpty) {
      return 0;
    }
    final completedSteps = currentStepIndex;
    return (completedSteps / plan.steps.length).clamp(0.0, 1.0);
  }

  AgentPlanState copyWith({
    AgentPlan? plan,
    int? currentStepIndex,
    bool? isProcessing,
    Object? errorMessage = _kNoOverride,
  }) {
    return AgentPlanState(
      plan: plan ?? this.plan,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      isProcessing: isProcessing ?? this.isProcessing,
      errorMessage: identical(errorMessage, _kNoOverride)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  static const _kNoOverride = Object();
}

