// Cache manager for processed images
// Caches final processed image results to avoid reprocessing

import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../isolates/isolate_communication.dart';

/// Cache entry for processed images
class _ProcessingCacheEntry {
  final Uint8List imageBytes;
  final DateTime lastAccessed;
  final int size; // Size in bytes

  _ProcessingCacheEntry({
    required this.imageBytes,
    required this.lastAccessed,
    required this.size,
  });
}

/// Cache for processed images
class ProcessingCache {
  static final ProcessingCache _instance = ProcessingCache._internal();
  factory ProcessingCache() => _instance;
  ProcessingCache._internal();

  final Map<String, _ProcessingCacheEntry> _cache = {};
  int _maxSize = 300 * 1024 * 1024; // 300 MB default
  int _currentSize = 0;
  int _maxEntries = 50;

  /// Set maximum cache size in bytes
  void setMaxSize(int bytes) {
    _maxSize = bytes;
    _evictIfNeeded();
  }

  /// Set maximum number of cache entries
  void setMaxEntries(int count) {
    _maxEntries = count;
    _evictIfNeeded();
  }

  /// Get cached processed image or null if not in cache
  img.Image? get(String key) {
    final entry = _cache[key];
    if (entry != null) {
      // Update last accessed time
      _cache[key] = _ProcessingCacheEntry(
        imageBytes: entry.imageBytes,
        lastAccessed: DateTime.now(),
        size: entry.size,
      );
      return img.decodeImage(entry.imageBytes);
    }
    return null;
  }

  /// Put processed image in cache
  void put(String key, img.Image image) {
    final imageBytes = Uint8List.fromList(img.encodePng(image));
    final size = imageBytes.length;

    // Remove old entry if exists
    final oldEntry = _cache[key];
    if (oldEntry != null) {
      _currentSize -= oldEntry.size;
    }

    // Add new entry
    _cache[key] = _ProcessingCacheEntry(
      imageBytes: imageBytes,
      lastAccessed: DateTime.now(),
      size: size,
    );
    _currentSize += size;

    _evictIfNeeded();
  }

  /// Evict entries if cache is too large
  void _evictIfNeeded() {
    // Evict by entry count first
    while (_cache.length > _maxEntries) {
      _evictLRU();
    }

    // Evict by size
    while (_currentSize > _maxSize && _cache.isNotEmpty) {
      _evictLRU();
    }
  }

  /// Evict least recently used entry
  void _evictLRU() {
    if (_cache.isEmpty) return;

    String? lruKey;
    DateTime? lruTime;

    for (final entry in _cache.entries) {
      if (lruTime == null || entry.value.lastAccessed.isBefore(lruTime)) {
        lruTime = entry.value.lastAccessed;
        lruKey = entry.key;
      }
    }

    if (lruKey != null) {
      final entry = _cache[lruKey]!;
      _currentSize -= entry.size;
      _cache.remove(lruKey);
    }
  }

  /// Clear all cache entries
  void clear() {
    _cache.clear();
    _currentSize = 0;
  }

  /// Remove specific entry
  void remove(String key) {
    final entry = _cache[key];
    if (entry != null) {
      _currentSize -= entry.size;
      _cache.remove(key);
    }
  }

  /// Get cache statistics
  Map<String, dynamic> getStats() {
    return {
      'entries': _cache.length,
      'size': _currentSize,
      'maxSize': _maxSize,
      'maxEntries': _maxEntries,
    };
  }
}

/// Generate cache key for processed image
String processedImageCacheKey(String imagePath, Map<String, dynamic> params) {
  final paramsHash = hashParams(params);
  return 'processed_${imagePath}_$paramsHash';
}

