import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';

class SettingsService {
  static const String _keyApiBaseUrl = 'api_base_url';
  static const String _keyTextExtractorApiBaseUrl = 'text_extractor_api_base_url';
  static const String _keyMoveApiBaseUrl = 'move_api_base_url';

  // Get API Base URL (from storage or default)
  static Future<String> getApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiBaseUrl) ?? AppConfig.apiBaseUrlConst;
  }

  // Get Text Extractor API Base URL
  static Future<String> getTextExtractorApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyTextExtractorApiBaseUrl) ?? AppConfig.textExtractorApiBaseUrlConst;
  }

  // Get Move API Base URL
  static Future<String> getMoveApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyMoveApiBaseUrl) ?? AppConfig.moveApiBaseUrlConst;
  }

  // Set API Base URL
  static Future<void> setApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiBaseUrl, url);
  }

  // Set Text Extractor API Base URL
  static Future<void> setTextExtractorApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyTextExtractorApiBaseUrl, url);
  }

  // Set Move API Base URL
  static Future<void> setMoveApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMoveApiBaseUrl, url);
  }

  // Reset all to defaults
  static Future<void> resetToDefaults() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyApiBaseUrl);
    await prefs.remove(_keyTextExtractorApiBaseUrl);
    await prefs.remove(_keyMoveApiBaseUrl);
  }
}

