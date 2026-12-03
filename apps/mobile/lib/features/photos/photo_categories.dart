// Photo categories for the Photos tab: RevYne's suggested counts, the mapping from Google's category strings and
// the grouping/count logic. Pure Dart (no Flutter).
//
// The "x of 3" targets are RevYne's own suggestion for a good start (Cover and Logo: 1), not a Google rule.
// Other has no target: it holds ADDITIONAL and anything unknown.
import '../google_content/content_repository.dart';

enum PhotoTab {
  all('All', 0, null, null, 'common.all'),
  cover('Cover', 1, PhotoCategory.cover, null, 'photos.cat.COVER'),
  logo('Logo', 1, PhotoCategory.logo, null, 'photos.cat.LOGO'),
  outside('Outside', 3, PhotoCategory.exterior, 'Exterior', 'photos.cat.EXTERIOR'),
  inside('Inside', 3, PhotoCategory.interior, 'Interior', 'photos.cat.INTERIOR'),
  products('Products', 3, PhotoCategory.product, 'Product', 'photos.cat.PRODUCT'),
  atWork('At work', 3, PhotoCategory.atWork, 'At work', 'photos.cat.AT_WORK'),
  team('Team', 3, PhotoCategory.teams, 'Team', 'photos.cat.TEAMS'),
  other('Other', 0, null, null, 'photos.cat.OTHER');

  const PhotoTab(this.label, this.target, this.uploadCategory, this.guideName, this.key);

  final String label;

  /// i18n key of [label].
  final String key;

  /// RevYne's suggested number of photos (0 = no target: All and Other).
  final int target;

  /// What gbp-content photo_add accepts for this tab. Null for All and Other.
  final PhotoCategory? uploadCategory;

  /// Name of the matching row in photoGuideCategories (null for All, Cover, Logo, Other).
  final String? guideName;

  bool get hasTarget => target > 0;

  /// The category tabs, without All.
  static List<PhotoTab> get categories => [for (final t in values) if (t != all) t];
}

/// Which tab a Google category string belongs to. Google files the business logo as
/// PROFILE on some profiles (the owner's own does), so PROFILE counts as Logo.
/// ADDITIONAL, null and unknown values are Other.
PhotoTab tabForGoogleCategory(String? category) {
  switch (category) {
    case 'COVER':
      return PhotoTab.cover;
    case 'LOGO':
    case 'PROFILE':
      return PhotoTab.logo;
    case 'EXTERIOR':
      return PhotoTab.outside;
    case 'INTERIOR':
      return PhotoTab.inside;
    case 'PRODUCT':
      return PhotoTab.products;
    case 'AT_WORK':
      return PhotoTab.atWork;
    case 'TEAMS':
      return PhotoTab.team;
  }
  return PhotoTab.other;
}

class PhotoGroups {
  const PhotoGroups({required this.all, required this.byTab});

  factory PhotoGroups.from(List<GbpPhoto> photos) {
    final byTab = {for (final t in PhotoTab.categories) t: <GbpPhoto>[]};
    for (final p in photos) {
      byTab[tabForGoogleCategory(p.category)]!.add(p);
    }
    return PhotoGroups(all: photos, byTab: byTab);
  }

  final List<GbpPhoto> all;
  final Map<PhotoTab, List<GbpPhoto>> byTab;

  List<GbpPhoto> photosFor(PhotoTab t) => t == PhotoTab.all ? all : byTab[t] ?? const [];

  int count(PhotoTab t) => photosFor(t).length;

  /// A tick: the suggested number is reached (never for All and Other).
  bool done(PhotoTab t) => t.hasTarget && count(t) >= t.target;
}

/// Chip counter: "2 of 3", or just the count where there is no target.
String progressLabel(PhotoGroups g, PhotoTab t) => t.hasTarget ? '${g.count(t)} of ${t.target}' : '${g.count(t)}';

/// Pages through every photo, at most [maxPages] pages, stopping when there is no next token (or it repeats).
Future<List<GbpPhoto>> loadAllPhotos(Future<PhotoPage> Function({String? pageToken}) fetch, {int maxPages = 10}) async {
  final out = <GbpPhoto>[];
  String? token;
  for (var i = 0; i < maxPages; i++) {
    final page = await fetch(pageToken: token);
    out.addAll(page.photos);
    final next = page.nextPageToken;
    if (next == null || next.isEmpty || next == token) break;
    token = next;
  }
  return out;
}
