import 'package:flutter/services.dart';
import '../utils/onnxruntime_impl.dart' if (dart.library.html) '../utils/onnxruntime_stub.dart';
import '../config/app_config.dart';

OrtSession? _depthSession;

Future<OrtSession> getDepthModel() async {
  if (_depthSession != null) return _depthSession!;

  final raw = await rootBundle.load(AppConfig.depthModelPath);
  final bytes = raw.buffer.asUint8List();

  OrtEnv.instance.init();
  final sessionOptions = OrtSessionOptions();

  _depthSession = OrtSession.fromBuffer(bytes, sessionOptions);

  return _depthSession!;
}
