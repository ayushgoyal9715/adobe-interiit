// Cache manager for model outputs (depth maps, SAM masks, colorization results)
// Uses LRU eviction policy with configurable size limits

import 'dart:typed_data';

/// Cache entry for model outputs
class _ModelCacheEntry<T> {
  final T data;
  final DateTime lastAccessed;
  final int size; // Approximate size in bytes

  _ModelCacheEntry({
    required this.data,
    required this.lastAccessed,
    required this.size,
  });
}

/// Generic cache for model outputs
class ModelCache<T> {
  final Map<String, _ModelCacheEntry<T>> _cache = {};
  int _maxSize = 200 * 1024 * 1024; // 200 MB default
  int _currentSize = 0;
  int _maxEntries = 100;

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

  /// Estimate data size in bytes
  int _estimateSize(T data) {
    if (data is List) {
      if (data.isEmpty) return 8; // Empty list overhead
      if (data.first is List) {
        // Nested list (e.g., List<List<double>>)
        int total = 0;
        for (final row in data) {
          if (row is List) {
            total += row.length * 8; // Assume 8 bytes per element
          }
        }
        return total;
      } else {
        return data.length * 8; // Assume 8 bytes per element
      }
    } else if (data is Float32List) {
      return data.length * 4; // 4 bytes per float32
    }
    return 1024; // Default estimate
  }

  /// Get cached data or null if not in cache
  T? get(String key) {
    final entry = _cache[key];
    if (entry != null) {
      // Update last accessed time
      _cache[key] = _ModelCacheEntry(
        data: entry.data,
        lastAccessed: DateTime.now(),
        size: entry.size,
      );
      return entry.data;
    }
    return null;
  }

  /// Put data in cache
  void put(String key, T data) {
    final size = _estimateSize(data);

    // Remove old entry if exists
    final oldEntry = _cache[key];
    if (oldEntry != null) {
      _currentSize -= oldEntry.size;
    }

    // Add new entry
    _cache[key] = _ModelCacheEntry(
      data: data,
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

/// Global cache instances
final ModelCache<List<List<double>>> depthMapCache = ModelCache<List<List<double>>>();
final ModelCache<List<List<bool>>> samMaskCache = ModelCache<List<List<bool>>>();
final ModelCache<Uint8List> colorizationCache = ModelCache<Uint8List>();

/// Generate cache key for depth map
String depthMapCacheKey(String imagePath) {
  return 'depth_$imagePath';
}

/// Generate cache key for SAM mask
String samMaskCacheKey(String imagePath, double x, double y, double width, double height) {
  return 'sam_${imagePath}_${x.toStringAsFixed(2)}_${y.toStringAsFixed(2)}_${width.toStringAsFixed(2)}_${height.toStringAsFixed(2)}';
}

/// Generate cache key for colorization
String colorizationCacheKey(String imagePath, {String? maskHash}) {
  if (maskHash != null) {
    return 'colorization_${imagePath}_$maskHash';
  }
  return 'colorization_$imagePath';
}

