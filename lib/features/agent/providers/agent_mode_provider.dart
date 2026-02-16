import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tracks whether Agent Mode is currently steering the editor flow.
final agentModeProvider = StateProvider<bool>((ref) => false);

