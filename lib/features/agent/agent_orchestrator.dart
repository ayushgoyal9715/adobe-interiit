import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/image_state.dart';
import '../../../features/editor/screens/editor_screen.dart';
import 'models/agent_step.dart';
import 'models/agent_tool.dart';
import 'providers/agent_mode_provider.dart';
import 'providers/agent_plan_provider.dart';
import 'services/agent_tools_registry.dart';
import 'services/gemini_service.dart';

/// Coordinates planning, navigation, and lifecycle events for Agent Mode.
class AgentOrchestrator {
  AgentOrchestrator();

  Future<void> startFromUserPrompt(BuildContext context, String prompt) async {
    final imageState = ImageState();
    if (imageState.selectedImage == null) {
      ProviderScope.containerOf(context)
          .read(agentPlanProvider.notifier)
          .setError('Select an image before starting Agent Mode.');
      return;
    }

    final planNotifier = ProviderScope.containerOf(
      context,
    ).read(agentPlanProvider.notifier);
    planNotifier
      ..setProcessing(true)
      ..setError(null);

    try {
      final toolsJson = AgentToolsRegistry.instance.buildToolsJsonCatalog();
      final plan = await GeminiService.instance.generatePlan(
        userPrompt: prompt,
        toolsJson: toolsJson,
      );
      planNotifier
        ..setPlan(plan)
        ..setProcessing(false);

      ProviderScope.containerOf(
        context,
      ).read(agentModeProvider.notifier).state = true;

      final firstStep = plan.steps.first;
      // Replace VideoTestScreen so back navigation goes to home/editor
      await _openStep(context: context, step: firstStep, replaceCurrent: true);
    } catch (error, stackTrace) {
      planNotifier
        ..setProcessing(false)
        ..setError(_mapError(error));
      ProviderScope.containerOf(
        context,
      ).read(agentModeProvider.notifier).state = false;
      debugPrint('Agent plan generation failed: $error\n$stackTrace');
      // Re-throw the error so calling code can handle it
      rethrow;
    }
  }

  Future<void> goToNextStep(BuildContext context) async {
    try {
      final container = ProviderScope.containerOf(context);
      final notifier = container.read(agentPlanProvider.notifier);
      final state = container.read(agentPlanProvider);

      if (!state.hasPlan) {
        debugPrint(
          '[AgentOrchestrator] No plan available, cannot move to next step',
        );
        return;
      }

      if (state.isLastStep) {
        debugPrint(
          '[AgentOrchestrator] Last step reached, completing workflow',
        );
        await _completeWorkflow(context);
        return;
      }

      debugPrint(
        '[AgentOrchestrator] Moving to next step from step ${state.currentStepIndex}',
      );

      // Save current step's changes before moving to next (if any)
      final imageState = ImageState();
      if (imageState.processedImage != null) {
        debugPrint(
          '[AgentOrchestrator] Committing processed image as base for next step',
        );
        // Commit the processed image as the new base for next step
        imageState.commitProcessedImageAsBase();
      } else {
        debugPrint(
          '[AgentOrchestrator] No processed image to commit, proceeding to next step',
        );
      }

      // Get the next step index before advancing
      final nextIndex = state.currentStepIndex + 1;
      final plan = state.plan!;

      if (nextIndex >= plan.steps.length) {
        debugPrint(
          '[AgentOrchestrator] Already at last step, completing workflow',
        );
        await _completeWorkflow(context);
        return;
      }

      // Get the next step before advancing
      final nextStep = plan.steps[nextIndex];
      debugPrint(
        '[AgentOrchestrator] Next step will be: ${nextStep.toolId} at index $nextIndex',
      );

      // Advance to next step in the notifier
      final advanced = notifier.goToNextStep();
      if (!advanced) {
        debugPrint('[AgentOrchestrator] Failed to advance to next step');
        return;
      }

      debugPrint(
        '[AgentOrchestrator] Successfully advanced, opening next step: ${nextStep.toolId}',
      );
      await _openStep(context: context, step: nextStep, replaceCurrent: true);
    } catch (e, stackTrace) {
      debugPrint('[AgentOrchestrator] Error in goToNextStep: $e');
      debugPrint('[AgentOrchestrator] Stack trace: $stackTrace');
      // Show error to user
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error moving to next step: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> goToPreviousStep(BuildContext context) async {
    try {
      if (!context.mounted) {
        debugPrint(
          '[AgentOrchestrator] Context not mounted in goToPreviousStep',
        );
        return;
      }

      final container = ProviderScope.containerOf(context);
      final notifier = container.read(agentPlanProvider.notifier);
      final state = container.read(agentPlanProvider);

      if (!state.hasPlan) {
        debugPrint(
          '[AgentOrchestrator] No plan available, cannot go to previous step',
        );
        return;
      }

      debugPrint(
        '[AgentOrchestrator] Going to previous step from step ${state.currentStepIndex}',
      );

      // Remove all changes on current step before going back
      final imageState = ImageState();
      // Reset processed image to null to show the base image from previous step
      if (imageState.processedImage != null) {
        imageState.setProcessedImage(null);
      }

      final wentBack = notifier.goToPreviousStep();
      if (!wentBack) {
        debugPrint('[AgentOrchestrator] Failed to go back to previous step');
        return;
      }

      final updatedState = container.read(agentPlanProvider);
      final prevStep = updatedState.currentStep;
      if (prevStep == null) {
        debugPrint('[AgentOrchestrator] Previous step is null');
        return;
      }

      debugPrint(
        '[AgentOrchestrator] Opening previous step: ${prevStep.toolId}',
      );
      if (context.mounted) {
        await _openStep(context: context, step: prevStep, replaceCurrent: true);
      }
    } catch (e, stackTrace) {
      debugPrint('[AgentOrchestrator] Error in goToPreviousStep: $e');
      debugPrint('[AgentOrchestrator] Stack trace: $stackTrace');
      // Show error to user
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error going to previous step: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> skipCurrentStep(BuildContext context) async {
    final container = ProviderScope.containerOf(context);
    final notifier = container.read(agentPlanProvider.notifier);
    final state = container.read(agentPlanProvider);
    if (!state.hasPlan) return;

    final advanced = notifier.goToNextStep();
    if (!advanced) {
      await _completeWorkflow(context);
      return;
    }
    final updatedState = container.read(agentPlanProvider);
    final nextStep = updatedState.currentStep;
    if (nextStep == null) return;

    await _openStep(context: context, step: nextStep, replaceCurrent: true);
  }

  Future<void> cancelAgentMode(BuildContext context) async {
    final container = ProviderScope.containerOf(context);
    container.read(agentModeProvider.notifier).state = false;
    container.read(agentPlanProvider.notifier).clearPlan();

    // Navigate back to editor screen (manual editing)
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const EditorScreen()),
      (route) => false, // Remove all previous routes
    );
  }

  Future<void> exitAgentModeWithReset(BuildContext context) async {
    debugPrint('[AgentOrchestrator] exitAgentModeWithReset called');
    
    // Reset image to original
    final imageState = ImageState();
    if (imageState.originalImage != null) {
      debugPrint('[AgentOrchestrator] Resetting image to original...');
      await imageState.resetToOriginalImage();
      debugPrint('[AgentOrchestrator] Image reset to original completed');
    } else {
      debugPrint('[AgentOrchestrator] No original image to reset to');
    }
    
    // Exit agent mode and navigate back
    await cancelAgentMode(context);
  }

  Future<void> _completeWorkflow(BuildContext context) async {
    try {
      debugPrint('[AgentOrchestrator] Completing workflow...');

      // Commit the final processed image as the base image for editor screen
      final imageState = ImageState();
      if (imageState.processedImage != null) {
        debugPrint(
          '[AgentOrchestrator] Committing processed image as base before completing workflow',
        );
        imageState.commitProcessedImageAsBase();
      } else {
        debugPrint('[AgentOrchestrator] No processed image to commit');
      }

      if (!context.mounted) {
        debugPrint(
          '[AgentOrchestrator] Context not mounted in _completeWorkflow',
        );
        return;
      }

      final container = ProviderScope.containerOf(context);
      container.read(agentModeProvider.notifier).state = false;
      container.read(agentPlanProvider.notifier).clearPlan();

      debugPrint('[AgentOrchestrator] Navigating to editor screen...');
      // Navigate to editor screen (manual editing) with the edited image
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const EditorScreen()),
          (route) => false, // Remove all previous routes
        );
      }
    } catch (e, stackTrace) {
      debugPrint('[AgentOrchestrator] Error in _completeWorkflow: $e');
      debugPrint('[AgentOrchestrator] Stack trace: $stackTrace');
      // Show error to user
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error completing workflow: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _openStep({
    required BuildContext context,
    required AgentStep step,
    required bool replaceCurrent,
  }) async {
    final tool = AgentToolsRegistry.instance.lookup(step.toolId);
    if (tool == null) {
      ProviderScope.containerOf(context)
          .read(agentPlanProvider.notifier)
          .setError("Unknown tool '${step.toolId}'. Skipping.");
      await skipCurrentStep(context);
      return;
    }

    final sanitizedParams =
        tool.paramValidator?.call(step.params) ??
        Map<String, dynamic>.from(step.params);

    // Create callbacks that capture the orchestrator instance
    final config = AgentScreenConfig(
      toolId: step.toolId,
      params: sanitizedParams,
      isAgentMode: true,
      onNext: () {
        debugPrint('[AgentOrchestrator] ⚡ onNext callback triggered');
        // Use the builder context to get the current navigator context
        final routeContext = context;
        if (routeContext.mounted) {
          goToNextStep(routeContext);
        } else {
          debugPrint(
            '[AgentOrchestrator] ❌ ERROR: Context not mounted when onNext called',
          );
        }
      },
      onSkip: () {
        debugPrint('[AgentOrchestrator] onSkip callback triggered');
        if (context.mounted) {
          skipCurrentStep(context);
        }
      },
      onPrevious: () {
        debugPrint('[AgentOrchestrator] onPrevious callback triggered');
        if (context.mounted) {
          goToPreviousStep(context);
        }
      },
      onCancel: () {
        debugPrint('[AgentOrchestrator] onCancel callback triggered');
        if (context.mounted) {
          cancelAgentMode(context);
        }
      },
      onExitAgentMode: () {
        debugPrint('[AgentOrchestrator] onExitAgentMode callback triggered');
        if (context.mounted) {
          cancelAgentMode(context);
        }
      },
      onExitAgentModeWithReset: () {
        debugPrint('[AgentOrchestrator] onExitAgentModeWithReset callback triggered');
        if (context.mounted) {
          exitAgentModeWithReset(context);
        }
      },
    );

    final route = MaterialPageRoute(
      builder: (routeContext) {
        // Update callbacks to use the route context
        final updatedConfig = AgentScreenConfig(
          toolId: config.toolId,
          params: config.params,
          isAgentMode: config.isAgentMode,
          onNext: () {
            debugPrint('[AgentOrchestrator] ⚡ onNext from route builder');
            goToNextStep(routeContext);
          },
          onSkip: () {
            debugPrint('[AgentOrchestrator] onSkip from route builder');
            if (routeContext.mounted) {
              skipCurrentStep(routeContext);
            }
          },
          onPrevious: () {
            debugPrint('[AgentOrchestrator] ⚡ onPrevious from route builder');
            if (routeContext.mounted) {
              goToPreviousStep(routeContext);
            }
          },
          onCancel: () {
            debugPrint('[AgentOrchestrator] onCancel from route builder');
            if (routeContext.mounted) {
              cancelAgentMode(routeContext);
            }
          },
          onExitAgentMode: () {
            debugPrint(
              '[AgentOrchestrator] onExitAgentMode from route builder',
            );
            if (routeContext.mounted) {
              cancelAgentMode(routeContext);
            }
          },
          onExitAgentModeWithReset: () {
            debugPrint(
              '[AgentOrchestrator] onExitAgentModeWithReset from route builder',
            );
            if (routeContext.mounted) {
              exitAgentModeWithReset(routeContext);
            }
          },
        );
        return tool.buildScreen(routeContext, updatedConfig);
      },
    );

    if (replaceCurrent) {
      await Navigator.of(context).pushReplacement(route);
    } else {
      await Navigator.of(context).push(route);
    }
  }

  String _mapError(Object error) {
    if (error is FormatException) {
      return "Couldn't understand Gemini's response. Try again.";
    }
    return 'Agent Mode encountered an unexpected error. Please retry.';
  }
}
