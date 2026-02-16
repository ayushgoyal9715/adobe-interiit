import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Custom animated snackbar content with smooth fade and scale animations
class _AnimatedSnackBarContent extends StatefulWidget {
  final Widget child;

  const _AnimatedSnackBarContent({
    required this.child,
  });

  @override
  State<_AnimatedSnackBarContent> createState() => _AnimatedSnackBarContentState();
}

class _AnimatedSnackBarContentState extends State<_AnimatedSnackBarContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 0.9,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}

/// Utility class for showing themed snackbars throughout the app
class SnackbarUtils {
  /// Shows a success snackbar with green accent
  static void showSuccess(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showThemed(
      context,
      message,
      type: SnackbarType.success,
      duration: duration,
      action: action,
    );
  }

  /// Shows an error snackbar with red accent
  static void showError(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    SnackBarAction? action,
  }) {
    _showThemed(
      context,
      message,
      type: SnackbarType.error,
      duration: duration,
      action: action,
    );
  }

  /// Shows an info snackbar with blue accent
  static void showInfo(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showThemed(
      context,
      message,
      type: SnackbarType.info,
      duration: duration,
      action: action,
    );
  }

  /// Shows a warning snackbar with orange accent
  static void showWarning(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showThemed(
      context,
      message,
      type: SnackbarType.warning,
      duration: duration,
      action: action,
    );
  }

  /// Shows a default snackbar with purple accent (theme color)
  static void show(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    _showThemed(
      context,
      message,
      type: SnackbarType.default_,
      duration: duration,
      action: action,
    );
  }

  static void _showThemed(
    BuildContext context,
    String message, {
    required SnackbarType type,
    required Duration duration,
    SnackBarAction? action,
  }) {
    if (!context.mounted) return;

    final theme = Theme.of(context);
    final accentColor = _getAccentColor(type);
    
    // Smaller font size for error messages
    final isError = type == SnackbarType.error;
    final fontSize = isError ? 12.0 : 14.0;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: _AnimatedSnackBarContent(
            child: Row(
              children: [
                if (type != SnackbarType.default_)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _getIcon(type),
                  ),
                Expanded(
                  child: Text(
                    message,
                    style: theme.snackBarTheme.contentTextStyle?.copyWith(
                      color: AppTheme.text,
                      fontSize: fontSize,
                    ),
                  ),
                ),
              ],
            ),
          ),
          backgroundColor: AppTheme.panel,
          behavior: SnackBarBehavior.floating,
          duration: duration,
          action: action,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: accentColor.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          showCloseIcon: true,
          closeIconColor: AppTheme.textSecondary,
          dismissDirection: DismissDirection.horizontal,
        ),
      );
  }

  static Color _getAccentColor(SnackbarType type) {
    switch (type) {
      case SnackbarType.success:
        return const Color(0xFF4CAF50);
      case SnackbarType.error:
        return const Color(0xFFF44336);
      case SnackbarType.warning:
        return const Color(0xFFFF9800);
      case SnackbarType.info:
        return const Color(0xFF2196F3);
      case SnackbarType.default_:
        return AppTheme.accent;
    }
  }

  static Widget _getIcon(SnackbarType type) {
    IconData iconData;
    Color iconColor = _getAccentColor(type);

    switch (type) {
      case SnackbarType.success:
        iconData = Icons.check_circle_outline;
        break;
      case SnackbarType.error:
        iconData = Icons.error_outline;
        break;
      case SnackbarType.warning:
        iconData = Icons.warning_amber_rounded;
        break;
      case SnackbarType.info:
        iconData = Icons.info_outline;
        break;
      case SnackbarType.default_:
        iconData = Icons.notifications_outlined;
        break;
    }

    return Icon(
      iconData,
      color: iconColor,
      size: 20,
    );
  }
}

enum SnackbarType {
  success,
  error,
  warning,
  info,
  default_,
}

