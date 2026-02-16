// Assumptions:
// - App starts with HomeScreen
// - Uses dark theme by default
// - Material3 is enabled
// - No debug banner

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/splash_screen.dart';
import 'services/model_warmup_service.dart';
import 'features/home/screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables (.env is gitignored; user must create it locally)
  await _loadEnv();

  // Warm up startup models (SAM and Depth) before running app
  // Skip on web since ONNX runtime (FFI) is not supported
  if (!kIsWeb) {
    await ModelWarmupService.instance.warmUpStartupModels();
  } else {
    debugPrint('Skipping model warmup on web platform (ONNX runtime not supported)');
  }

  runApp(const ProviderScope(child: App()));
}

Future<void> _loadEnv() async {
  try {
    // For mobile builds, load from assets
    await dotenv.load(fileName: 'assets/.env');
    debugPrint('Environment variables loaded successfully from assets/.env');
  } catch (e) {
    // Fallback: try loading from root (for development/desktop)
    try {
      await dotenv.load(fileName: '.env');
      debugPrint('Environment variables loaded from root .env file');
    } catch (e2) {
      debugPrint('WARNING: Failed to load .env file: $e2');
      debugPrint('The app will run, but Agent Mode will not work without GEMINI_API_KEY');
      debugPrint('To fix: Create assets/.env with: GEMINI_API_KEY=your_key');
    }
  }
}

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    // Warm up lazy models (Colorization) after first frame renders
    // Skip on web since ONNX runtime (FFI) is not supported
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ModelWarmupService.instance.warmUpLazyModels();
      });
    }
  }

  void _onSplashComplete() {
    setState(() {
      _isInitialized = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Adobe Image Editor',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
        child: _isInitialized
            ? const HomeScreen(key: ValueKey('home'))
            : SplashScreen(
                key: const ValueKey('splash'),
                onInitializationComplete: _onSplashComplete,
              ),
      ),
    );
  }
}
