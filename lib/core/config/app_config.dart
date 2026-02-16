import '../services/settings_service.dart';

class AppConfig {
  static const String depthModelPath =
      "assets/depth/depth_anything_v2_vits.onnx";

  /// CPU only — onnxruntime package for Flutter doesn't support GPU yet
  static const bool useCPU = true;

  /// Enable depth cache
  static bool depthCacheEnabled = true;

  /// Default API base URL for CosXL and other API endpoints
  static const String _defaultApiBaseUrl =
      "http://adobe.knowhere.site/feature";

  /// Default API base URL for Text Extractor service
  static const String _defaultTextExtractorApiBaseUrl =
      "http://adobe.knowhere.site/feature";

  /// Default API base URL for Move/Drag and Drop service
  static const String _defaultMoveApiBaseUrl =
      "http://adobe.knowhere.site/api/v1";

  /// API base URL for CosXL and other API endpoints
  /// Returns stored value or default
  static Future<String> get apiBaseUrl async =>
      await SettingsService.getApiBaseUrl();

  /// API base URL for Text Extractor service
  /// Returns stored value or default
  static Future<String> get textExtractorApiBaseUrl async =>
      await SettingsService.getTextExtractorApiBaseUrl();

  /// API base URL for Move/Drag and Drop service
  /// Returns stored value or default
  static Future<String> get moveApiBaseUrl async =>
      await SettingsService.getMoveApiBaseUrl();

  // Const versions for backwards compatibility and default values
  static const String apiBaseUrlConst = _defaultApiBaseUrl;
  static const String textExtractorApiBaseUrlConst = _defaultTextExtractorApiBaseUrl;
  static const String moveApiBaseUrlConst = _defaultMoveApiBaseUrl;
}
