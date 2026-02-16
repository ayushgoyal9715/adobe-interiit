import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import '../../../core/config/env.dart';
import '../models/agent_plan.dart';

/// Handles communication with Gemini for agent planning.
class GeminiService {
  GeminiService._({GenerativeModel? model})
    : _model =
          model ??
          GenerativeModel(model: 'gemini-2.5-flash', apiKey: Env.geminiKey);

  static final GeminiService instance = GeminiService._();

  final GenerativeModel _model;

  /// Requests a JSON-only plan from Gemini using the provided prompt.
  Future<AgentPlan> generatePlan({
    required String userPrompt,
    required String toolsJson,
  }) async {
    final prompt = _buildPrompt(userPrompt: userPrompt, toolsJson: toolsJson);

    final response = await _model.generateContent([Content.text(prompt)]);
    final text = response.text;
    if (text == null) {
      throw const FormatException('Gemini returned an empty response');
    }

    final cleaned = _extractJson(text);
    final decoded = jsonDecode(cleaned) as Map<String, dynamic>;
    return AgentPlan.fromJson(decoded);
  }

  String _buildPrompt({required String userPrompt, required String toolsJson}) {
    return '''
You are an expert AI image editor inside a Flutter app. You must craft precise editing plans.

Rules:
1. Respond with **JSON ONLY** (no prose, no Markdown, no code fences).
2. Output format: {"steps":[{"toolId":"remove","params":{"mask":"people"}}, ...]}
3. Use only the provided tool catalog with exact toolId values.
4. Provide at most 5 steps. Omit params if not needed.

Available tools (JSON):
$toolsJson

User prompt:
$userPrompt
''';
  }

  String _extractJson(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      final endFenceIndex = trimmed.lastIndexOf('```');
      if (endFenceIndex > 0) {
        return trimmed.substring(3, endFenceIndex).trim();
      }
    }
    return trimmed;
  }
}
