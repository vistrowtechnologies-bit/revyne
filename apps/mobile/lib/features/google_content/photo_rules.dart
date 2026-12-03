// Pre-upload photo checks and the "What to upload?" guide. Pure Dart, no Flutter imports.
//
// Port of apps/web-preview/src/lib/photoRules.ts and components/PhotoGuide.tsx. Every number and tip is from
// COMPETITOR_STUDY.md, "Google's own photo and video rules" (Google Business Profile Help 6103862 and 6123536,
// Maps policy 7411351). Only rules stated there are used:
//   Photos: JPG or PNG; 10 KB to 5 MB; recommended 720 x 720 px; minimum 250 x 250 px.
// Not stated there, so not checked: logo size, cover-photo ratio, any video format.
//
// What the check can know on the phone: the picker (pickPhoto) already downsizes to at most 2048 px and
// re-encodes at quality 85, so the bytes checked here are the copy RevYne will upload, not the original file.
// Focus, lighting, stock photos, screenshots, filters and so on cannot be judged by code; they are only reminders.
// Google, not RevYne, decides what goes live.

class PhotoLimits {
  static const int minBytes = 10 * 1024; // 10 KB
  static const int maxBytes = 5 * 1024 * 1024; // 5 MB
  static const int minPx = 250;
  static const int recommendedPx = 720;
}

class PhotoMeta {
  const PhotoMeta({required this.type, required this.size, required this.width, required this.height});

  /// MIME type, e.g. image/jpeg.
  final String type;

  /// Size in bytes.
  final int size;
  final int width;
  final int height;
}

/// An i18n key plus its {placeholder} values, for one message of a [PhotoCheck].
typedef PhotoMsgKey = (String, Map<String, String>);

class PhotoCheck {
  const PhotoCheck({this.errors = const [], this.warnings = const [], this.errorKeys = const [], this.warningKeys = const []});

  /// Translation keys, in the same order as [errors] / [warnings] (the English text stays the source of truth).
  final List<PhotoMsgKey> errorKeys;
  final List<PhotoMsgKey> warningKeys;

  /// Hard rules from Google's specs. If any, do not upload.
  final List<String> errors;

  /// Advice only. Never blocks.
  final List<String> warnings;

  bool get ok => errors.isEmpty;
}

String _kb(int n) => '${(n / 1024).toStringAsFixed(0)} KB';
String _mb(int n) => '${(n / 1024 / 1024).toStringAsFixed(1)} MB';

/// Subjective rules code cannot judge. Shown as a reminder, never as a block.
const List<String> photoReminderKeys = ['photoRules.reminder.1', 'photoRules.reminder.2'];

const List<String> photoReminders = [
  'RevYne cannot tell whether a photo is in focus, well lit, a stock photo or heavily filtered. Google decides.',
  'Use a photo you took at the place. Avoid stock photos, screenshots, collages, added text or borders.',
];

PhotoCheck checkPhoto(PhotoMeta m) {
  final errors = <String>[];
  final warnings = <String>[];
  final errorKeys = <PhotoMsgKey>[];
  final warningKeys = <PhotoMsgKey>[];
  final t = m.type.toLowerCase();
  if (t != 'image/jpeg' && t != 'image/png') {
    errors.add('Google accepts JPG or PNG photos only.');
    errorKeys.add(('photoRules.err.format', const {}));
  }
  if (m.size > PhotoLimits.maxBytes) {
    errors.add("This photo is ${_mb(m.size)}. Google's limit is 5 MB.");
    errorKeys.add(('photoRules.err.tooBig', {'size': _mb(m.size)}));
  } else if (m.size < PhotoLimits.minBytes) {
    errors.add('This photo is only ${_kb(m.size)}. Google needs at least 10 KB.');
    errorKeys.add(('photoRules.err.tooSmall', {'size': _kb(m.size)}));
  }
  if (m.width < PhotoLimits.minPx || m.height < PhotoLimits.minPx) {
    errors.add('This photo is ${m.width} x ${m.height} px. Google needs at least 250 x 250 px.');
    errorKeys.add(('photoRules.err.px', {'w': '${m.width}', 'h': '${m.height}'}));
  } else if (m.width < PhotoLimits.recommendedPx || m.height < PhotoLimits.recommendedPx) {
    warnings.add('This photo is ${m.width} x ${m.height} px. Google recommends 720 x 720 px or more.');
    warningKeys.add(('photoRules.warn.px', {'w': '${m.width}', 'h': '${m.height}'}));
  }
  return PhotoCheck(errors: errors, warnings: warnings, errorKeys: errorKeys, warningKeys: warningKeys);
}

/// The verdict for a photo whose pixels could not be read: the other rules plus an unreadable-file error.
PhotoCheck checkUnreadablePhoto({required String type, required int size}) {
  final base = checkPhoto(PhotoMeta(type: type, size: size, width: PhotoLimits.recommendedPx, height: PhotoLimits.recommendedPx));
  return PhotoCheck(
    errors: [...base.errors, 'This file could not be read as a photo.'],
    errorKeys: [...base.errorKeys, ('photoRules.err.unreadable', const {})],
  );
}

/// MIME type from a file name, as the web does from File.type. Anything but .png/.jpg/.jpeg is reported as-is.
String mimeFromName(String name) {
  final n = name.toLowerCase();
  if (n.endsWith('.png')) return 'image/png';
  if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
  return 'application/octet-stream';
}

class PhotoCategoryGuide {
  const PhotoCategoryGuide(this.name, this.min, this.tip, {this.image, this.keyBase, this.minKey});
  final String name;
  final String min;
  final String tip;

  /// i18n keys: `photoGuide.[keyBase].name` / `.tip` and [minKey] (null: stays English).
  final String? keyBase;
  final String? minKey;
  String? get nameKey => keyBase == null ? null : 'photoGuide.$keyBase.name';
  String? get tipKey => keyBase == null ? null : 'photoGuide.$keyBase.tip';

  /// Bundled example photo (generated, text-free, not of the owner's business).
  final String? image;
}

const String photoGuideTitle = 'What to upload?';
const String photoGuideLead = "Google's advice for business photos. Real photos, in focus and well lit, that show the place as it is.";

const List<PhotoCategoryGuide> photoGuideCategories = [
  PhotoCategoryGuide('Exterior', 'At least 3', 'Shoot from each direction people approach, and at different times of day.', image: 'assets/guide/exterior.jpg', keyBase: 'exterior', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('Interior', 'At least 3', "Show a truthful view from a customer's position and capture the atmosphere.", image: 'assets/guide/interior.jpg', keyBase: 'interior', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('Product', 'At least 3', 'Your most popular items, evenly lit.', image: 'assets/guide/product.jpg', keyBase: 'product', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('At work', 'At least 3', 'Your team providing different services.', image: 'assets/guide/at-work.jpg', keyBase: 'atWork', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('Food and drink', 'At least 3', 'Your most popular items, evenly lit.', image: 'assets/guide/food-drink.jpg', keyBase: 'food', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('Common areas', 'At least 1 each', 'One photo for each common area.', image: 'assets/guide/common-areas.jpg', keyBase: 'common', minKey: 'photoGuide.min1each'),
  PhotoCategoryGuide('Rooms', 'At least 3', 'Cover all room types.', image: 'assets/guide/rooms.jpg', keyBase: 'rooms', minKey: 'photoGuide.min3'),
  PhotoCategoryGuide('Team', 'At least 3', 'Informal photos that show personalities.', image: 'assets/guide/team.jpg', keyBase: 'team', minKey: 'photoGuide.min3'),
];

const String photoGuideCoverNote =
    'Cover photo and logo: Google gives no tip beyond choosing what best represents your business. We found no size rule for a logo.';

const List<String> photoGuideAvoidKeys = [
  'photoGuide.avoid.1',
  'photoGuide.avoid.2',
  'photoGuide.avoid.3',
  'photoGuide.avoid.4',
  'photoGuide.avoid.5',
  'photoGuide.avoid.6',
  'photoGuide.avoid.7',
  'photoGuide.avoid.8',
];

const List<String> photoGuideAvoid = [
  'Stock photos. Upload media you took at the place with a camera.',
  'Screenshots, GIFs and collages.',
  'Heavy filters or heavy editing. A filter is only fine if the photo still shows the place clearly and accurately.',
  'Added text or borders. Any text or graphics must be relevant to the place and not distracting.',
  'Identifiable people who have not agreed to be shown.',
  "Other people's images.",
  'The same photo uploaded again and again.',
  'Promotions, prices or sales calls for restricted goods such as alcohol, gambling, tobacco, guns, medical or financial products. A menu in the background is fine.',
];

const String photoGuideFileRule = 'Photo files: JPG or PNG, 10 KB to 5 MB, at least 250 x 250 px. Google recommends 720 x 720 px.';

const String photoGuideNote =
    'Google, not RevYne, decides what goes live. It can take 24 to 48 hours. Google shows photos on Search and Maps only after your profile is verified, and low-quality photos may be removed.';
