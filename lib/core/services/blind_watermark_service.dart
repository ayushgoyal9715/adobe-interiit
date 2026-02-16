// Blind watermark service - high-level API
// Similar to Python WaterMark class

import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import '../utils/image_utils.dart';
import 'blind_watermark_core.dart';

class BlindWatermarkService {
  final int passwordWm;
  final int passwordImg;
  final List<int> blockShape;
  final String mode;
  final int? processes;

  BlindWatermarkCore? _bwmCore;
  List<bool>? _wmBit;
  int _wmSize = 0;

  BlindWatermarkService({
    this.passwordWm = 1,
    this.passwordImg = 1,
    this.blockShape = const [4, 4],
    this.mode = 'common',
    this.processes,
  }) {
    _bwmCore = BlindWatermarkCore(
      passwordImg: passwordImg,
      mode: mode,
      processes: processes,
    );
  }

  /// Reads an image from file or image object
  Future<img.Image?> readImg({String? filename, img.Image? image}) async {
    img.Image? loadedImage;

    if (image != null) {
      loadedImage = image;
    } else if (filename != null) {
      final file = File(filename);
      if (!file.existsSync()) {
        throw Exception("Image file '$filename' not found");
      }
      loadedImage = await decodeImageFile(file);
      if (loadedImage == null) {
        throw Exception("Image file '$filename' not read");
      }
    } else {
      throw Exception('Either filename or image must be provided');
    }

    _bwmCore!.readImgArr(img: loadedImage);
    return loadedImage;
  }

  /// Reads watermark from image, string, or bit array
  void readWm(dynamic wmContent, {String mode = 'img'}) {
    if (mode != 'img' && mode != 'str' && mode != 'bit') {
      throw Exception("mode must be one of ('img', 'str', 'bit')");
    }

    List<bool> wmBit;

    if (mode == 'img') {
      // wmContent should be a File path or img.Image
      if (wmContent is String) {
        final file = File(wmContent);
        if (!file.existsSync()) {
          throw Exception('Watermark file "$wmContent" not found');
        }
        final imageBytes = file.readAsBytesSync();
        final wm = img.decodeImage(imageBytes);
        if (wm == null) {
          throw Exception('Watermark file "$wmContent" not read');
        }
        // Convert to grayscale and flatten
        final gray = wm.numChannels == 1 ? wm : img.grayscale(wm);
        wmBit = List.generate(
          gray.width * gray.height,
          (i) {
            final x = i % gray.width;
            final y = i ~/ gray.width;
            return gray.getPixel(x, y).r > 128;
          },
        );
      } else if (wmContent is img.Image) {
        final gray = wmContent.numChannels == 1
            ? wmContent
            : img.grayscale(wmContent);
        wmBit = List.generate(
          gray.width * gray.height,
          (i) {
            final x = i % gray.width;
            final y = i ~/ gray.width;
            return gray.getPixel(x, y).r > 128;
          },
        );
      } else {
        throw Exception('Invalid watermark image format');
      }
    } else if (mode == 'str') {
      // Convert string to bits
      final bytes = utf8.encode(wmContent);
      final hexString = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      final binaryString = BigInt.parse(hexString, radix: 16).toRadixString(2);
      wmBit = binaryString.split('').map((c) => c == '1').toList();
    } else {
      // mode == 'bit'
      wmBit = List<bool>.from(wmContent);
    }

    _wmSize = wmBit.length;

    // Encrypt watermark with password_wm
    final random = math.Random(passwordWm);
    final indices = List.generate(_wmSize, (i) => i);
    indices.shuffle(random);
    final shuffled = List<bool>.filled(_wmSize, false);
    for (int i = 0; i < _wmSize; i++) {
      shuffled[indices[i]] = wmBit[i];
    }
    _wmBit = shuffled;

    _bwmCore!.readWm(_wmBit!);
  }

  /// Embeds watermark into the image
  Future<img.Image> embed({
    String? filename,
    int? compressionRatio,
  }) async {
    if (_bwmCore == null) {
      throw Exception('Watermark core not initialized');
    }

    final embedImg = _bwmCore!.embed();

    if (filename != null) {
      Uint8List imageBytes;
      if (filename.endsWith('.jpg') || filename.endsWith('.jpeg')) {
        imageBytes = img.encodeJpg(embedImg, quality: compressionRatio ?? 95);
      } else if (filename.endsWith('.png')) {
        imageBytes = img.encodePng(embedImg);
      } else {
        imageBytes = img.encodePng(embedImg);
      }

      final file = File(filename);
      await file.writeAsBytes(imageBytes);
    }

    return embedImg;
  }

  /// Decrypts extracted watermark
  List<double> extractDecrypt(List<double> wmAvg) {
    final wmIndex = List.generate(_wmSize, (i) => i);
    final random = math.Random(passwordWm);
    wmIndex.shuffle(random);

    final decrypted = List<double>.filled(_wmSize, 0.0);
    for (int i = 0; i < _wmSize; i++) {
      decrypted[wmIndex[i]] = wmAvg[i];
    }

    return decrypted;
  }

  /// Extracts watermark from embedded image
  Future<dynamic> extract({
    String? filename,
    img.Image? embedImg,
    required List<int> wmShape,
    String? outWmName,
    String mode = 'img',
  }) async {
    if (wmShape.isEmpty) {
      throw Exception('wmShape needed');
    }

    img.Image? image = embedImg;
    if (filename != null) {
      final file = File(filename);
      if (!file.existsSync()) {
        throw Exception("Image file '$filename' not found");
      }
      image = await decodeImageFile(file);
      if (image == null) {
        throw Exception("Image file '$filename' not read");
      }
    }

    if (image == null) {
      throw Exception('Either filename or embedImg must be provided');
    }

    _wmSize = wmShape.reduce((a, b) => a * b);

    List<double> wmAvg;
    if (mode == 'str' || mode == 'bit') {
      wmAvg = _bwmCore!.extractWithKmeans(image: image, wmShape: wmShape);
    } else {
      wmAvg = _bwmCore!.extract(image: image, wmShape: wmShape);
    }

    // Decrypt
    final wm = extractDecrypt(wmAvg);

    // Convert to specified format
    if (mode == 'img') {
      final wmImage = img.Image(width: wmShape[1], height: wmShape[0]);
      for (int y = 0; y < wmShape[0]; y++) {
        for (int x = 0; x < wmShape[1]; x++) {
          final idx = y * wmShape[1] + x;
          final value = (wm[idx] * 255).clamp(0, 255).toInt();
          wmImage.setPixel(x, y, img.ColorRgb8(value, value, value));
        }
      }

      if (outWmName != null) {
        final wmBytes = img.encodePng(wmImage);
        final file = File(outWmName);
        await file.writeAsBytes(wmBytes);
      }

      return wmImage;
    } else if (mode == 'str') {
      final binaryString = wm.map((i) => (i >= 0.5) ? '1' : '0').join();
      try {
        final bigInt = BigInt.parse(binaryString, radix: 2);
        final hexString = bigInt.toRadixString(16);
        // Pad hex string to even length
        final paddedHex = hexString.length.isOdd ? '0$hexString' : hexString;
        final bytes = Uint8List.fromList(
          List.generate(
            paddedHex.length ~/ 2,
            (i) => int.parse(paddedHex.substring(i * 2, i * 2 + 2), radix: 16),
          ),
        );
        return utf8.decode(bytes, allowMalformed: true);
      } catch (e) {
        return '';
      }
    } else {
      // mode == 'bit'
      return wm;
    }
  }

  /// Get watermark bit length
  int get wmBitLength => _wmSize;
}

