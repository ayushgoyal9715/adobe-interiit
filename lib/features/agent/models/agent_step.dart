/// Represents a single tool invocation within an agent plan.
class AgentStep {
  AgentStep({
    required this.toolId,
    Map<String, dynamic>? params,
  }) : params = params ?? const {};

  final String toolId;
  final Map<String, dynamic> params;

  factory AgentStep.fromJson(Map<String, dynamic> json) {
    final toolId = json['toolId'];
    if (toolId is! String || toolId.isEmpty) {
      throw const FormatException('Each step requires a non-empty toolId');
    }

    final paramsRaw = json['params'];
    return AgentStep(
      toolId: toolId,
      params: paramsRaw is Map<String, dynamic>
          ? Map<String, dynamic>.from(paramsRaw)
          : const {},
    );
  }

  Map<String, dynamic> toJson() => {
        'toolId': toolId,
        'params': params,
      };
}

