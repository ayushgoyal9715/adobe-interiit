// LRU cache for decoded images
// Improves performance by avoiding repeated image decoding

import 'dart:io';
import 'package:image/image.dart' as img;

class _CacheEntry {
  final img.Image image;
  final DateTime lastAccessed;
  final int size; // Approximate size in bytes

  _CacheEntry({
    required this.image,
    required this.lastAccessed,
    required this.size,
  });
}

class ImageCache {
  static final ImageCache _instance = ImageCache._internal();
  factory ImageCache() => _instance;
  ImageCache._internal();

  final Map<String, _CacheEntry> _cache = {};
  int _maxSize = 100 * 1024 * 1024; // 100 MB default
  int _currentSize = 0;
  int _maxEntries = 50; // Maximum number of cached images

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

  /// Get cache key from file path and modification time
  String _getCacheKey(File file) {
    try {
      final stat = file.statSync();
      return '${file.path}_${stat.modified.millisecondsSinceEpoch}';
    } catch (e) {
      // Fallback to just path if stat fails
      return file.path;
    }
  }

  /// Estimate image size in bytes
  int _estimateImageSize(img.Image image) {
    // Rough estimate: width * height * 4 bytes (RGBA)
    return image.width * image.height * 4;
  }

  /// Get cached image or null if not in cache
  img.Image? get(File file) {
    final key = _getCacheKey(file);
    final entry = _cache[key];

    if (entry != null) {
      // Update last accessed time
      _cache[key] = _CacheEntry(
        image: entry.image,
        lastAccessed: DateTime.now(),
        size: entry.size,
      );
      return entry.image;
    }

    return null;
  }

  /// Put image in cache
  void put(File file, img.Image image) {
    final key = _getCacheKey(file);
    final size = _estimateImageSize(image);

    // Remove old entry if exists
    final oldEntry = _cache[key];
    if (oldEntry != null) {
      _currentSize -= oldEntry.size;
    }

    // Add new entry
    _cache[key] = _CacheEntry(
      image: image,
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
