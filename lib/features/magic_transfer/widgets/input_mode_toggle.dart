// Input mode toggle widget (Text Prompt vs Reference Image)

import 'package:flutter/material.dart';

class InputModeToggle extends StatelessWidget {
  final String inputMode; // 'text' or 'reference'
  final Function(String) onModeChanged;

  const InputModeToggle({
    super.key,
    required this.inputMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    // Aesthetic color palette matching the design
    final Color bgCard = const Color(0xFF1E1E26); // Card background
    final Color accentStart = const Color(0xFF7F00FF); // Violet
    final Color accentEnd = const Color(0xFFE100FF); // Neon Pink

    return Container(
      height: 60,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bgCard,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          )
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonWidth = (constraints.maxWidth - 8) / 2; // Account for padding
          final indicatorLeft = inputMode == 'text' ? 4.0 : buttonWidth + 4;
          
          return Stack(
            children: [
              // Sliding indicator background
              AnimatedPositioned(
                duration: const Duration(milliseconds: 400),
                curve: Curves.fastOutSlowIn,
                left: indicatorLeft,
                width: buttonWidth,
                top: 4,
                bottom: 4,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(colors: [accentStart, accentEnd]),
                    boxShadow: [
                      BoxShadow(
                        color: accentStart.withOpacity(0.5),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                ),
              ),
              // Buttons row
              Row(
                children: [
                  _buildTabButton("Text Prompt", 'text', accentStart, accentEnd),
                  _buildTabButton("Ref Image", 'reference', accentStart, accentEnd),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTabButton(String text, String mode, Color color1, Color color2) {
    final bool isSelected = inputMode == mode;
    
    return Expanded(
      child: GestureDetector(
        onTap: () => onModeChanged(mode),
        behavior: HitTestBehavior.opaque,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 400),
          curve: Curves.fastOutSlowIn,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white54,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 15,
            letterSpacing: 0.5,
          ),
          child: Container(
            alignment: Alignment.center,
            child: Text(text),
          ),
        ),
      ),
    );
  }
}

