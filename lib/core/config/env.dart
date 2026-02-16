import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Provides strongly typed access to environment variables.
class Env {
  Env._();

  /// Returns the Gemini API key from the .env file.
  ///
  /// Throws a [StateError] if the key is missing or empty so we fail fast
  /// during agent initialization rather than later in the workflow.
  static String get geminiKey {
    try {
      // Check if dotenv is initialized
      if (!dotenv.isInitialized) {
        throw StateError(
          'Environment variables not loaded. Please ensure assets/.env file exists and the app has been rebuilt.',
        );
      }

      final value = dotenv.env['GEMINI_API_KEY'];
      if (value == null || value.isEmpty) {
        throw StateError(
          'GEMINI_API_KEY is not set in assets/.env file. '
          'Please create assets/.env with: GEMINI_API_KEY=your_key_here',
        );
      }

      // Remove quotes if present (dotenv should handle this, but just in case)
      var cleaned = value.trim();
      if ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
          (cleaned.startsWith("'") && cleaned.endsWith("'"))) {
        cleaned = cleaned.substring(1, cleaned.length - 1);
      }
      return cleaned;
    } catch (e) {
      if (e is StateError) {
        rethrow;
      }
      // Handle NotInitializedError from flutter_dotenv
      throw StateError(
        'Environment variables not loaded. Please ensure assets/.env file exists and the app has been rebuilt. '
        'Error: $e',
      );
    }
  }
}
