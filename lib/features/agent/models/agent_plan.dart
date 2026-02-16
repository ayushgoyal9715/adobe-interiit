import 'agent_step.dart';

/// A full ordered plan returned by Gemini.
class AgentPlan {
  const AgentPlan({required this.steps});

  factory AgentPlan.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'];
    if (rawSteps is! List) {
      throw const FormatException('Plan must include a steps array');
    }

    final steps = rawSteps
        .whereType<Map<String, dynamic>>()
        .map(AgentStep.fromJson)
        .toList();

    if (steps.isEmpty) {
      throw const FormatException('Plan must contain at least one step');
    }

    return AgentPlan(steps: steps);
  }

  final List<AgentStep> steps;

  bool get isEmpty => steps.isEmpty;

  Map<String, dynamic> toJson() => {
        'steps': steps.map((step) => step.toJson()).toList(),
      };
}

