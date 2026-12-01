import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../business/business_repository.dart';
import '../google_content/content_repository.dart';
import 'photo_categories.dart';

/// Every photo on the owner's Google profile (up to 10 pages), for the category counts and grids.
final allGbpPhotosProvider = FutureProvider<PhotoGroups>(retry: (_, _) => null, (ref) async {
  final b = await ref.watch(myBusinessProvider.future);
  if (b == null || !b.isVerified) throw const ContentException('Link your Google Business Profile first.');
  final repo = ref.watch(contentRepositoryProvider);
  return PhotoGroups.from(await loadAllPhotos(({String? pageToken}) => repo.photos(pageToken: pageToken)));
});
