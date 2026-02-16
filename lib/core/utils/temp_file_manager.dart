// Temporary file manager for automatic cleanup
// Tracks and cleans up all temporary files created by the app

import 'dart:io';

class TempFileManager {
  static final TempFileManager _instance = TempFileManager._internal();
  factory TempFileManager() => _instance;
  TempFileManager._internal();

  final Set<File> _trackedFiles = {};
  bool _isCleaningUp = false;

  /// Register a temporary file for tracking
  void registerFile(File file) {
    _trackedFiles.add(file);
  }

  /// Unregister a file (e.g., when it's manually deleted)
  void unregisterFile(File file) {
    _trackedFiles.remove(file);
  }

  /// Clean up a specific file
  Future<void> cleanupFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
      _trackedFiles.remove(file);
    } catch (e) {
      print('[TempFileManager] Error cleaning up file ${file.path}: $e');
    }
  }

  /// Clean up all tracked temporary files
  Future<void> cleanupAll() async {
    if (_isCleaningUp) return;
    _isCleaningUp = true;

    try {
      final filesToClean = List<File>.from(_trackedFiles);
      for (final file in filesToClean) {
        await cleanupFile(file);
      }
      _trackedFiles.clear();
    } catch (e) {
      print('[TempFileManager] Error during cleanup: $e');
    } finally {
      _isCleaningUp = false;
    }
  }

  /// Clean up old files (older than specified duration)
  Future<void> cleanupOldFiles({
    Duration maxAge = const Duration(hours: 1),
  }) async {
    final now = DateTime.now();
    final filesToClean = <File>[];

    for (final file in _trackedFiles) {
      try {
        if (await file.exists()) {
          final stat = await file.stat();
          final age = now.difference(stat.modified);
          if (age > maxAge) {
            filesToClean.add(file);
          }
        } else {
          // File doesn't exist, remove from tracking
          filesToClean.add(file);
        }
      } catch (e) {
        // Error accessing file, try to clean it up
        filesToClean.add(file);
      }
    }

    for (final file in filesToClean) {
      await cleanupFile(file);
    }
  }

  /// Get count of tracked files
  int get trackedFileCount => _trackedFiles.length;

  /// Get list of tracked file paths (for debugging)
  List<String> get trackedFilePaths {
    return _trackedFiles.map((f) => f.path).toList();
  }
}
