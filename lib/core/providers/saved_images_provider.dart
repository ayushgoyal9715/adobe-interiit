import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/saved_image.dart';
import '../services/saved_images_service.dart';

/// Provider for saved images state
final savedImagesProvider = FutureProvider<List<SavedImage>>((ref) async {
  return SavedImagesService().getRecentImages(limit: 20);
});

/// Provider to refresh saved images
final refreshSavedImagesProvider = Provider<void>((ref) {
  ref.invalidate(savedImagesProvider);
});

