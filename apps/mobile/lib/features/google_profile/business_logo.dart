// The business's own logo from its Google Business Profile.
//
// No new Google call: it reads the photo list the Google tab already loads
// (gbpPhotosProvider) and picks the one Google files as the logo. When there is
// none (not linked, no logo uploaded, offline, broken link) it shows the
// business's first letter, never a made-up image.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../google_content/content_repository.dart';

/// Google's category for the logo photo. `PROFILE` is what newer profiles report.
const _logoCategories = ['LOGO', 'PROFILE'];

/// The logo photo's address, or null when the photos do not include one.
/// `LOGO` wins over `PROFILE`; the sharper original wins over the thumbnail.
String? logoUrl(Iterable<GbpPhoto> photos) {
  for (final category in _logoCategories) {
    for (final p in photos) {
      if (p.category == category && p.url.isNotEmpty) return p.url;
    }
  }
  return null;
}

/// First letter of the business name, upper case; "?" when the name is empty.
String logoInitial(String? name) {
  final t = (name ?? '').trim();
  return t.isEmpty ? '?' : String.fromCharCode(t.runes.first).toUpperCase();
}

/// null while loading or when the profile is not linked / the photos failed.
final businessLogoUrlProvider = Provider<String?>((ref) {
  final page = ref.watch(gbpPhotosProvider).value;
  return page == null ? null : logoUrl(page.photos);
});

class BusinessLogo extends ConsumerWidget {
  const BusinessLogo({super.key, required this.name, this.size = 56, this.radius});

  final String? name;
  final double size;

  /// Corner radius; defaults to a rounded square (size * 0.29).
  final double? radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(businessLogoUrlProvider);
    final r = radius ?? size * 0.29;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.violet50, borderRadius: BorderRadius.circular(r)),
      child: Text(
        logoInitial(name),
        style: TextStyle(color: AppColors.violet, fontWeight: FontWeight.w800, fontSize: size * 0.42),
      ),
    );
    if (url == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (_, child, progress) => progress == null ? child : fallback,
      ),
    );
  }
}
