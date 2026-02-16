import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

class CatalogueParameterControls extends StatelessWidget {
  final int height;
  final int width;
  final double guidanceScale;
  final int numInferenceSteps;
  final int seed;
  final String showType;
  final bool showAdvanced;
  final ValueChanged<bool> onShowAdvancedChanged;
  final ValueChanged<int> onHeightChanged;
  final ValueChanged<int> onWidthChanged;
  final ValueChanged<double> onGuidanceScaleChanged;
  final ValueChanged<int> onNumInferenceStepsChanged;
  final ValueChanged<int> onSeedChanged;
  final ValueChanged<String> onShowTypeChanged;

  const CatalogueParameterControls({
    super.key,
    required this.height,
    required this.width,
    required this.guidanceScale,
    required this.numInferenceSteps,
    required this.seed,
    required this.showType,
    required this.showAdvanced,
    required this.onShowAdvancedChanged,
    required this.onHeightChanged,
    required this.onWidthChanged,
    required this.onGuidanceScaleChanged,
    required this.onNumInferenceStepsChanged,
    required this.onSeedChanged,
    required this.onShowTypeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => onShowAdvancedChanged(!showAdvanced),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.panel,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Advanced Parameters',
                    style: TextStyle(
                      color: colors.muted,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Icon(
                    showAdvanced ? Icons.expand_less : Icons.expand_more,
                    color: colors.muted,
                  ),
                ],
              ),
            ),
          ),
          if (showAdvanced) ...[
            const SizedBox(height: 16),
            _buildSlider(
              context,
              label: 'Height',
              value: height.toDouble(),
              min: 256,
              max: 1024,
              divisions: 48,
              onChanged: (value) => onHeightChanged(value.toInt()),
            ),
            _buildSlider(
              context,
              label: 'Width',
              value: width.toDouble(),
              min: 256,
              max: 1024,
              divisions: 48,
              onChanged: (value) => onWidthChanged(value.toInt()),
            ),
            _buildSlider(
              context,
              label: 'Guidance Scale',
              value: guidanceScale,
              min: 1.0,
              max: 10.0,
              divisions: 90,
              onChanged: onGuidanceScaleChanged,
            ),
            _buildSlider(
              context,
              label: 'Inference Steps',
              value: numInferenceSteps.toDouble(),
              min: 10,
              max: 50,
              divisions: 40,
              onChanged: (value) => onNumInferenceStepsChanged(value.toInt()),
            ),
            _buildSlider(
              context,
              label: 'Seed',
              value: seed.toDouble(),
              min: 0,
              max: 1000,
              divisions: 100,
              onChanged: (value) => onSeedChanged(value.toInt()),
            ),
            const SizedBox(height: 12),
            _buildDropdown(
              context,
              label: 'Show Type',
              value: showType,
              items: const [
                'follow spatial image',
                'follow height & width',
                'all outputs',
              ],
              onChanged: onShowTypeChanged,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlider(
    BuildContext context, {
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.muted,
                fontSize: 12,
              ),
            ),
            Text(
              value.toStringAsFixed(value % 1 == 0 ? 0 : 1),
              style: TextStyle(
                color: colors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          activeColor: colors.accent,
          inactiveColor: colors.muted.withValues(alpha: 0.2),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildDropdown(
    BuildContext context, {
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    final colors = Theme.of(context).extension<AppColors>()!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: colors.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.muted.withValues(alpha: 0.2),
            ),
          ),
          child: DropdownButton<String>(
            value: value,
            isExpanded: true,
            underline: const SizedBox(),
            dropdownColor: colors.panel,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            items: items.map((item) {
              return DropdownMenuItem(
                value: item,
                child: Text(item),
              );
            }).toList(),
            onChanged: (newValue) {
              if (newValue != null) {
                onChanged(newValue);
              }
            },
          ),
        ),
      ],
    );
  }
}





