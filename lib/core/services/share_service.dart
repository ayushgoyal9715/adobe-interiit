// Share Service - Handles sharing images using native share sheet

import 'dart:io';
import 'package:share_plus/share_plus.dart';

class ShareService {
  static final ShareService _instance = ShareService._internal();
  factory ShareService() => _instance;
  ShareService._internal();

  /// Share an image file using the native share sheet
  /// 
  /// [imageFile] - The file to share
  /// [text] - Optional text to include with the share
  Future<void> shareImage(File imageFile, {String? text}) async {
    try {
      if (!await imageFile.exists()) {
        throw Exception('Image file does not exist');
      }

      // Get filename from path
      final fileName = imageFile.path.split('/').last;

      // Create XFile from File for sharing
      final xFile = XFile(
        imageFile.path,
        mimeType: 'image/png',
        name: fileName,
      );

      // Share with optional text
      await Share.shareXFiles(
        [xFile],
        text: text,
        subject: text,
      );
    } catch (e) {
      throw Exception('Failed to share image: $e');
    }
  }

  /// Share image with custom subject
  Future<void> shareImageWithSubject(
    File imageFile, {
    String? subject,
    String? text,
  }) async {
    try {
      if (!await imageFile.exists()) {
        throw Exception('Image file does not exist');
      }

      final fileName = imageFile.path.split('/').last;

      final xFile = XFile(
        imageFile.path,
        mimeType: 'image/png',
        name: fileName,
      );

      await Share.shareXFiles(
        [xFile],
        text: text,
        subject: subject ?? 'Shared from Adobe Spatia',
      );
    } catch (e) {
      throw Exception('Failed to share image: $e');
    }
  }
}

