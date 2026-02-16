import 'package:flutter/material.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _apiBaseUrlController;
  late TextEditingController _textExtractorApiBaseUrlController;
  late TextEditingController _moveApiBaseUrlController;
  bool _isLoading = true;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _apiBaseUrlController = TextEditingController();
    _textExtractorApiBaseUrlController = TextEditingController();
    _moveApiBaseUrlController = TextEditingController();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    final apiBaseUrl = await SettingsService.getApiBaseUrl();
    final textExtractorApiBaseUrl = await SettingsService.getTextExtractorApiBaseUrl();
    final moveApiBaseUrl = await SettingsService.getMoveApiBaseUrl();

    setState(() {
      _apiBaseUrlController.text = apiBaseUrl;
      _textExtractorApiBaseUrlController.text = textExtractorApiBaseUrl;
      _moveApiBaseUrlController.text = moveApiBaseUrl;
      _isLoading = false;
      _hasChanges = false;
    });
  }

  void _onTextChanged() {
    setState(() => _hasChanges = true);
  }

  Future<void> _saveSettings() async {
    await SettingsService.setApiBaseUrl(_apiBaseUrlController.text.trim());
    await SettingsService.setTextExtractorApiBaseUrl(_textExtractorApiBaseUrlController.text.trim());
    await SettingsService.setMoveApiBaseUrl(_moveApiBaseUrlController.text.trim());
    
    setState(() => _hasChanges = false);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings saved successfully'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _resetToDefaults() async {
    await SettingsService.resetToDefaults();
    await _loadSettings();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Settings reset to defaults'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _apiBaseUrlController.dispose();
    _textExtractorApiBaseUrlController.dispose();
    _moveApiBaseUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>();
    if (colors == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Settings',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          if (_hasChanges)
            TextButton(
              onPressed: _saveSettings,
              child: const Text(
                'Save',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'API Configuration',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Configure API endpoints. Changes take effect after saving.',
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // API Base URL
                  _buildTextField(
                    label: 'API Base URL',
                    controller: _apiBaseUrlController,
                    hint: AppConfig.apiBaseUrlConst,
                    colors: colors,
                  ),
                  const SizedBox(height: 20),
                  
                  // Text Extractor API Base URL
                  _buildTextField(
                    label: 'Text Extractor API Base URL',
                    controller: _textExtractorApiBaseUrlController,
                    hint: AppConfig.textExtractorApiBaseUrlConst,
                    colors: colors,
                  ),
                  const SizedBox(height: 20),
                  
                  // Move API Base URL
                  _buildTextField(
                    label: 'Move API Base URL',
                    controller: _moveApiBaseUrlController,
                    hint: AppConfig.moveApiBaseUrlConst,
                    colors: colors,
                  ),
                  const SizedBox(height: 32),
                  
                  // Reset Button
                  Center(
                    child: OutlinedButton(
                      onPressed: _resetToDefaults,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: colors.muted),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                      child: Text(
                        'Reset to Defaults',
                        style: TextStyle(color: colors.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
      // Fixed Save/OK button at bottom
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(24.0),
        decoration: BoxDecoration(
          color: colors.background,
          border: Border(
            top: BorderSide(
              color: colors.muted.withOpacity(0.2),
              width: 1,
            ),
          ),
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.muted),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: colors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _hasChanges ? _saveSettings : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.accent,
                    disabledBackgroundColor: colors.muted.withOpacity(0.3),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Save',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required AppColors colors,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          onChanged: (_) => _onTextChanged(),
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: colors.muted.withOpacity(0.5)),
            filled: true,
            fillColor: colors.panel,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.muted.withOpacity(0.3)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.muted.withOpacity(0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.accent),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ],
    );
  }
}

