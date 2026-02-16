import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Thin wrapper around the speech_to_text plugin so UI can stay declarative.
class VoiceInputService {
  VoiceInputService._();

  static final VoiceInputService instance = VoiceInputService._();

  final SpeechToText _speechToText = SpeechToText();
  bool _initialized = false;

  bool get isListening => _speechToText.isListening;

  Future<bool> ensureAvailable() async {
    if (_initialized) {
      return _speechToText.isAvailable;
    }

    String? lastError;
    _initialized = await _speechToText.initialize(
      onError: (error) {
        lastError = error.errorMsg;
        debugPrint('Voice input error: ${error.errorMsg}');
      },
      onStatus: (status) => debugPrint('Voice input status: $status'),
    );
    
    if (!_initialized) {
      debugPrint('Speech recognition initialization failed. Error: $lastError');
      return false;
    }
    
    // Check if speech recognition is available
    final isAvailable = _speechToText.isAvailable;
    if (!isAvailable) {
      debugPrint('Speech recognition is not available. System may not support it or permissions may be denied.');
    }
    
    return isAvailable;
  }

  Future<void> startListening({
    required ValueChanged<String> onResult,
    ValueChanged<String>? onFinalResult,
    ValueChanged<String>? onError,
  }) async {
    // Ensure initialized (this will request permissions if needed)
    if (!_initialized) {
      await ensureAvailable();
    }

    // Try to start listening even if isAvailable is false
    // The plugin will request permissions when listen() is called
    try {
      await _speechToText.listen(
        listenMode: ListenMode.dictation,
        localeId: null,
        partialResults: true,
        cancelOnError: true,
        onResult: (result) {
          _handleResult(
            result,
            onPartial: onResult,
            onFinal: onFinalResult,
          );
        },
      );
    } catch (e) {
      debugPrint('Failed to start listening: $e');
      onError?.call('Failed to start speech recognition. Please check microphone permissions.');
    }
  }

  Future<void> stopListening() async {
    if (!_speechToText.isListening) return;
    await _speechToText.stop();
  }

  Future<void> cancelListening() async {
    if (!_speechToText.isListening) return;
    await _speechToText.cancel();
  }

  void _handleResult(
    SpeechRecognitionResult result, {
    required ValueChanged<String> onPartial,
    ValueChanged<String>? onFinal,
  }) {
    if (result.recognizedWords.isEmpty) {
      return;
    }
    onPartial(result.recognizedWords);

    if (result.finalResult) {
      onFinal?.call(result.recognizedWords);
    }
  }
}

