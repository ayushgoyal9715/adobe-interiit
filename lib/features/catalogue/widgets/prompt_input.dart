import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class CataloguePromptInput extends StatefulWidget {
  final String prompt;
  final ValueChanged<String> onPromptChanged;

  const CataloguePromptInput({
    super.key,
    required this.prompt,
    required this.onPromptChanged,
  });

  @override
  State<CataloguePromptInput> createState() => _CataloguePromptInputState();
}

class _CataloguePromptInputState extends State<CataloguePromptInput> {
  late TextEditingController _controller;
  final List<String> _templates = [
    "<MODEL> a person with fashion garment. <GARMENT> a garment. <TARGET> model with fashion garment",
    "Change the shirt to the fashion garment.",
    "<MODEL> a person with fashion garment. <GARMENT> The image shows a fashion garment. <TARGET> a smiling person with the garment in white background",
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.prompt);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyTemplate(String template) {
    _controller.text = template;
    widget.onPromptChanged(template);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prompt',
            style: TextStyle(
              color: colors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            onChanged: widget.onPromptChanged,
            maxLines: 3,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Enter prompt...',
              hintStyle: TextStyle(color: colors.muted),
              filled: true,
              fillColor: colors.panel,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: colors.muted.withValues(alpha: 0.2),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: colors.muted.withValues(alpha: 0.2),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: colors.accent,
                  width: 2,
                ),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _templates.map((template) {
              return GestureDetector(
                onTap: () => _applyTemplate(template),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.panel,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colors.muted.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Text(
                    'Template ${_templates.indexOf(template) + 1}',
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: 11,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}





