import '../google_reviews/reply_settings.dart';

/// An owner's business, as stored in `public.businesses`.
class Business {
  const Business({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.publicSlug,
    this.category,
    this.city,
    this.address,
    this.phone,
    this.googlePlaceId,
    this.googleReviewUrl,
    this.gbpLocation,
    this.verifiedAt,
    this.products = const [],
    this.reviewLanguages = const ['en'],
    this.replyTone = 'friendly',
    this.replySettings = ReplySettings.none,
    this.weeklyTargets,
    this.postingTime,
    this.festivalReligions,
  });

  final String id;
  final String ownerId;
  final String name;
  final String publicSlug;
  final String? category;
  final String? city;
  final String? address;
  final String? phone;
  final String? googlePlaceId;
  final String? googleReviewUrl;
  final String? gbpLocation;
  final DateTime? verifiedAt;
  final List<String> products;
  final List<String> reviewLanguages;
  final String replyTone;

  /// Per-rating AI reply length and language; missing key or column means defaults.
  final ReplySettings replySettings;

  /// Weekly to-do targets saved on the account (keys reply, ask, photo, post;
  /// each 1..50). Null when never set or the column does not exist yet; a
  /// missing key then means that row's default.
  final Map<String, int>? weeklyTargets;

  /// Preferred posting time: none, morning, afternoon or evening. Null when
  /// never set or the column does not exist yet.
  final String? postingTime;

  /// Religions whose festivals the owner celebrates (hindu, muslim, christian,
  /// sikh, jain, buddhist). An empty list means none picked; null when the
  /// column does not exist yet.
  final List<String>? festivalReligions;

  static const festivalReligionValues = ['hindu', 'muslim', 'christian', 'sikh', 'jain', 'buddhist'];

  /// Tolerant: null when the key is absent or not a list; otherwise only the
  /// allowed values, de-duplicated, at most six.
  static List<String>? parseFestivalReligions(Object? raw) {
    if (raw is! List) return null;
    final out = <String>[];
    for (final v in raw) {
      if (v is String && festivalReligionValues.contains(v) && !out.contains(v)) out.add(v);
    }
    return out.take(festivalReligionValues.length).toList();
  }

  static const postingTimeValues = ['none', 'morning', 'afternoon', 'evening'];

  /// Tolerant: ignores unknown keys and non-integers, clamps to 1..50, and
  /// returns null when nothing usable is left (`{}`, junk, wrong type).
  static Map<String, int>? parseWeeklyTargets(Object? raw) {
    if (raw is! Map) return null;
    final out = <String, int>{};
    for (final k in const ['reply', 'ask', 'photo', 'post']) {
      final v = raw[k];
      if (v is int) {
        out[k] = v.clamp(1, 50);
      } else if (v is double && v.isFinite && v == v.truncateToDouble()) {
        out[k] = v.toInt().clamp(1, 50);
      }
    }
    return out.isEmpty ? null : out;
  }

  static String? parsePostingTime(Object? raw) => raw is String && postingTimeValues.contains(raw) ? raw : null;

  /// True once Google confirmed the owner manages this Business Profile.
  bool get isVerified => verifiedAt != null;

  factory Business.fromJson(Map<String, dynamic> json) => Business(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        name: json['name'] as String,
        publicSlug: json['public_slug'] as String,
        category: json['category'] as String?,
        city: json['city'] as String?,
        address: json['address'] as String?,
        phone: json['phone'] as String?,
        googlePlaceId: json['google_place_id'] as String?,
        googleReviewUrl: json['google_review_url'] as String?,
        gbpLocation: json['gbp_location'] as String?,
        verifiedAt: json['verified_at'] == null ? null : DateTime.parse(json['verified_at'] as String),
        products: (json['products'] as List?)?.cast<String>() ?? const [],
        reviewLanguages: (json['review_languages'] as List?)?.cast<String>() ?? const ['en'],
        replyTone: json['reply_tone'] as String? ?? 'friendly',
        replySettings: ReplySettings.fromJson(json['reply_settings']),
        weeklyTargets: parseWeeklyTargets(json['weekly_targets']),
        postingTime: parsePostingTime(json['posting_time']),
        festivalReligions: parseFestivalReligions(json['festival_religions']),
      );
}
