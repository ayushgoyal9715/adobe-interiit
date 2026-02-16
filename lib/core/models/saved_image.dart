/// Model representing a saved image in the gallery
class SavedImage {
  final String id;
  final String filePath;
  final DateTime savedAt;
  final String? name;
  final int? fileSize; // in bytes

  SavedImage({
    required this.id,
    required this.filePath,
    required this.savedAt,
    this.name,
    this.fileSize,
  });

  /// Create SavedImage from JSON
  factory SavedImage.fromJson(Map<String, dynamic> json) {
    return SavedImage(
      id: json['id'] as String,
      filePath: json['filePath'] as String,
      savedAt: DateTime.parse(json['savedAt'] as String),
      name: json['name'] as String?,
      fileSize: json['fileSize'] as int?,
    );
  }

  /// Convert SavedImage to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'filePath': filePath,
      'savedAt': savedAt.toIso8601String(),
      'name': name,
      'fileSize': fileSize,
    };
  }

  /// Create a copy with updated fields
  SavedImage copyWith({
    String? id,
    String? filePath,
    DateTime? savedAt,
    String? name,
    int? fileSize,
  }) {
    return SavedImage(
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      savedAt: savedAt ?? this.savedAt,
      name: name ?? this.name,
      fileSize: fileSize ?? this.fileSize,
    );
  }
}

