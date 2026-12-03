// Per-rating AI reply settings. Mirrors businesses.reply_settings (jsonb) and the
// web app's lib/replySettings.ts. Pure Dart so it can be tested without Flutter.

enum ReplyLength {
  auto('auto', 'Automatic'),
  ultraShort('ultra_short', 'Very short'),
  short('short', 'Short'),
  medium('medium', 'Medium'),
  long('long', 'Long');

  const ReplyLength(this.wire, this.label);
  final String wire;
  final String label;
}

enum ReplyLanguage {
  same('same', "Review's language"),
  en('en', 'English'),
  hi('hi', 'Hindi'),
  hinglish('hinglish', 'Hinglish'),
  mr('mr', 'Marathi (मराठी)'),
  gu('gu', 'Gujarati (ગુજરાતી)'),
  ta('ta', 'Tamil (தமிழ்)'),
  te('te', 'Telugu (తెలుగు)'),
  kn('kn', 'Kannada (ಕನ್ನಡ)'),
  ml('ml', 'Malayalam (മലയാളം)'),
  bn('bn', 'Bengali (বাংলা)'),
  pa('pa', 'Punjabi (ਪੰਜਾਬੀ)'),
  or('or', 'Odia (ଓଡ଼ିଆ)'),
  ur('ur', 'Urdu (اردو)');

  const ReplyLanguage(this.wire, this.label);
  final String wire;
  final String label;

  /// English name only, e.g. "Marathi" (used in the sample note).
  String get englishName => label.split(' (').first;
}

/// high = 3 to 5 stars and unrated reviews; low = 1 to 2 stars.
enum ReplyGroup {
  high('high', '3–5 stars', 'For 3, 4 and 5 star reviews (and reviews without a rating).'),
  low('low', '1–2 stars', 'For 1 and 2 star reviews. Drafts always apologise, never argue, never offer refunds or freebies, and invite the customer to talk to you.');

  const ReplyGroup(this.wire, this.label, this.note);
  final String wire;
  final String label;
  final String note;
}

class GroupSettings {
  const GroupSettings({this.length = ReplyLength.auto, this.language = ReplyLanguage.same});

  final ReplyLength length;
  final ReplyLanguage language;

  bool get isDefault => length == ReplyLength.auto && language == ReplyLanguage.same;

  GroupSettings copyWith({ReplyLength? length, ReplyLanguage? language}) =>
      GroupSettings(length: length ?? this.length, language: language ?? this.language);

  /// Anything missing, unknown or of the wrong type becomes the default.
  factory GroupSettings.fromJson(Object? raw) {
    if (raw is! Map) return const GroupSettings();
    final l = raw['length'];
    final g = raw['language'];
    return GroupSettings(
      length: ReplyLength.values.where((v) => v.wire == l).firstOrNull ?? ReplyLength.auto,
      language: ReplyLanguage.values.where((v) => v.wire == g).firstOrNull ?? ReplyLanguage.same,
    );
  }

  @override
  bool operator ==(Object other) => other is GroupSettings && other.length == length && other.language == language;

  @override
  int get hashCode => Object.hash(length, language);
}

class ReplySettings {
  const ReplySettings({this.high = const GroupSettings(), this.low = const GroupSettings()});

  static const none = ReplySettings();

  final GroupSettings high;
  final GroupSettings low;

  GroupSettings of(ReplyGroup g) => g == ReplyGroup.high ? high : low;

  ReplySettings withGroup(ReplyGroup g, GroupSettings s) => g == ReplyGroup.high ? ReplySettings(high: s, low: low) : ReplySettings(high: high, low: s);

  /// Reads the stored JSON; a missing key, null or malformed value means "no settings".
  factory ReplySettings.fromJson(Object? raw) {
    if (raw is! Map) return const ReplySettings();
    return ReplySettings(high: GroupSettings.fromJson(raw['high']), low: GroupSettings.fromJson(raw['low']));
  }

  /// What is saved: only non-default values, so "no settings" stays `{}` and an
  /// empty group object is left out.
  Map<String, dynamic> toJson() {
    final out = <String, dynamic>{};
    for (final g in ReplyGroup.values) {
      final s = of(g);
      final v = <String, dynamic>{};
      if (s.length != ReplyLength.auto) v['length'] = s.length.wire;
      if (s.language != ReplyLanguage.same) v['language'] = s.language.wire;
      if (v.isNotEmpty) out[g.wire] = v;
    }
    return out;
  }

  @override
  bool operator ==(Object other) => other is ReplySettings && other.high == high && other.low == low;

  @override
  int get hashCode => Object.hash(high, low);
}

// Fixed example sentences (not AI), identical to the web app.
const Map<ReplyLanguage, Map<ReplyGroup, List<String>>> _samples = {
  ReplyLanguage.en: {
    ReplyGroup.high: ['Thank you so much for your kind words!', 'We are really glad you enjoyed your visit to {name}.', 'Your feedback means a lot to our team.', 'We look forward to welcoming you again soon.'],
    ReplyGroup.low: ['We are sorry to hear about your experience.', 'This is not the standard we aim for at {name}.', 'Please speak to our team directly so we can put it right.', 'Thank you for telling us; it helps us improve.'],
  },
  ReplyLanguage.hi: {
    ReplyGroup.high: ['आपके प्यारे शब्दों के लिए बहुत धन्यवाद!', 'हमें खुशी है कि आपको {name} आना अच्छा लगा।', 'आपकी राय हमारी टीम के लिए बहुत मायने रखती है।', 'हम जल्द ही आपका फिर से स्वागत करने की आशा करते हैं।'],
    ReplyGroup.low: ['आपके अनुभव के बारे में जानकर हमें खेद है।', '{name} में हम ऐसा अनुभव नहीं चाहते।', 'कृपया हमारी टीम से सीधे बात करें ताकि हम इसे ठीक कर सकें।', 'बताने के लिए धन्यवाद, इससे हमें सुधार करने में मदद मिलती है।'],
  },
  ReplyLanguage.hinglish: {
    ReplyGroup.high: ['Aapke pyaare words ke liye bahut thank you!', 'Humein khushi hai ki aapko {name} aana achha laga.', 'Aapka feedback hamari team ke liye bahut matter karta hai.', 'Jaldi phir milte hain!'],
    ReplyGroup.low: ['Aapke experience ke baare mein sunke humein afsos hai.', '{name} mein hum aisa experience nahi chahte.', 'Please hamari team se seedha baat kijiye, hum ise theek karenge.', 'Batane ke liye thank you, isse humein improve karne mein help milti hai.'],
  },
};

const Map<ReplyLength, int> _count = {ReplyLength.ultraShort: 1, ReplyLength.short: 2, ReplyLength.medium: 3, ReplyLength.long: 4, ReplyLength.auto: 3};

/// An example of the style for the settings sheet (fixed text, not an AI draft).
String sampleReply(ReplyGroup group, GroupSettings s, String businessName) {
  final lang = _samples.containsKey(s.language) ? s.language : ReplyLanguage.en;
  return _samples[lang]![group]!.take(_count[s.length]!).map((x) => x.replaceAll('{name}', businessName)).join(' ');
}
