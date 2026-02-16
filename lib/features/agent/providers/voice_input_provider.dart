import 'package:flutter_riverpod/flutter_riverpod.dart';

final voiceInputProvider =
    NotifierProvider<VoiceInputNotifier, VoiceInputState>(
  VoiceInputNotifier.new,
);

class VoiceInputNotifier extends Notifier<VoiceInputState> {
  @override
  VoiceInputState build() => const VoiceInputState();

  void setAvailability(bool isAvailable) {
    state = state.copyWith(isAvailable: isAvailable);
  }

  void setListening(bool isListening) {
    state = state.copyWith(isListening: isListening, errorMessage: null);
  }

  void setProcessing(bool isProcessing) {
    state = state.copyWith(isProcessing: isProcessing);
  }

  void setTranscript(String? transcript) {
    state = state.copyWith(transcript: transcript, errorMessage: null);
  }

  void setError(String? error) {
    state = state.copyWith(errorMessage: error);
  }

  void reset() {
    state = const VoiceInputState();
  }
}

class VoiceInputState {
  const VoiceInputState({
    this.isAvailable = false,
    this.isListening = false,
    this.isProcessing = false,
    this.transcript,
    this.errorMessage,
  });

  final bool isAvailable;
  final bool isListening;
  final bool isProcessing;
  final String? transcript;
  final String? errorMessage;

  VoiceInputState copyWith({
    bool? isAvailable,
    bool? isListening,
    bool? isProcessing,
    Object? transcript = _kNoOverride,
    Object? errorMessage = _kNoOverride,
  }) {
    return VoiceInputState(
      isAvailable: isAvailable ?? this.isAvailable,
      isListening: isListening ?? this.isListening,
      isProcessing: isProcessing ?? this.isProcessing,
      transcript: identical(transcript, _kNoOverride)
          ? this.transcript
          : transcript as String?,
      errorMessage: identical(errorMessage, _kNoOverride)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }

  static const _kNoOverride = Object();
}

