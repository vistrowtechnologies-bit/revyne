import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';

// Sentences copied from the web app's lib/replySettings.ts.
const en = {
  ReplyGroup.high: ['Thank you so much for your kind words!', 'We are really glad you enjoyed your visit to Acme.', 'Your feedback means a lot to our team.', 'We look forward to welcoming you again soon.'],
  ReplyGroup.low: ['We are sorry to hear about your experience.', 'This is not the standard we aim for at Acme.', 'Please speak to our team directly so we can put it right.', 'Thank you for telling us; it helps us improve.'],
};
const hi = {
  ReplyGroup.high: ['आपके प्यारे शब्दों के लिए बहुत धन्यवाद!', 'हमें खुशी है कि आपको Acme आना अच्छा लगा।', 'आपकी राय हमारी टीम के लिए बहुत मायने रखती है।', 'हम जल्द ही आपका फिर से स्वागत करने की आशा करते हैं।'],
  ReplyGroup.low: ['आपके अनुभव के बारे में जानकर हमें खेद है।', 'Acme में हम ऐसा अनुभव नहीं चाहते।', 'कृपया हमारी टीम से सीधे बात करें ताकि हम इसे ठीक कर सकें।', 'बताने के लिए धन्यवाद, इससे हमें सुधार करने में मदद मिलती है।'],
};
const hing = {
  ReplyGroup.high: ['Aapke pyaare words ke liye bahut thank you!', 'Humein khushi hai ki aapko Acme aana achha laga.', 'Aapka feedback hamari team ke liye bahut matter karta hai.', 'Jaldi phir milte hain!'],
  ReplyGroup.low: ['Aapke experience ke baare mein sunke humein afsos hai.', 'Acme mein hum aisa experience nahi chahte.', 'Please hamari team se seedha baat kijiye, hum ise theek karenge.', 'Batane ke liye thank you, isse humein improve karne mein help milti hai.'],
};
const counts = {ReplyLength.auto: 3, ReplyLength.ultraShort: 1, ReplyLength.short: 2, ReplyLength.medium: 3, ReplyLength.long: 4};

void main() {
  test('no settings, null, wrong types and missing keys all read as defaults', () {
    for (final raw in [null, <String, dynamic>{}, 'x', 5, [], {'high': 'x', 'low': null}]) {
      expect(ReplySettings.fromJson(raw), ReplySettings.none);
    }
    expect(Business.fromJson({'id': 'b', 'owner_id': 'o', 'name': 'N', 'public_slug': 's'}).replySettings, ReplySettings.none);
  });

  test('parses a stored value and round trips', () {
    final raw = {'high': {'length': 'short'}, 'low': {'length': 'ultra_short', 'language': 'hinglish'}};
    final s = ReplySettings.fromJson(raw);
    expect(s.high, const GroupSettings(length: ReplyLength.short));
    expect(s.low, const GroupSettings(length: ReplyLength.ultraShort, language: ReplyLanguage.hinglish));
    expect(s.toJson(), raw);
    expect(ReplySettings.fromJson(s.toJson()), s);
    final b = Business.fromJson({'id': 'b', 'owner_id': 'o', 'name': 'N', 'public_slug': 's', 'reply_settings': raw});
    expect(b.replySettings, s);
  });

  test('defaults and empty groups are omitted', () {
    expect(ReplySettings.none.toJson(), <String, dynamic>{});
    expect(const ReplySettings(high: GroupSettings(language: ReplyLanguage.hi)).toJson(), {'high': {'language': 'hi'}});
    expect(const ReplySettings(low: GroupSettings(length: ReplyLength.auto, language: ReplyLanguage.same)).toJson(), <String, dynamic>{});
  });

  test('unknown or malformed values fall back per field', () {
    final s = ReplySettings.fromJson({'high': {'length': 'huge', 'language': 'hi'}, 'low': {'length': 3, 'language': 'klingon'}});
    expect(s.high, const GroupSettings(language: ReplyLanguage.hi));
    expect(s.low, const GroupSettings());
  });

  test('examples match the web sentences for every group, length and language', () {
    final table = {ReplyLanguage.en: en, ReplyLanguage.hi: hi, ReplyLanguage.hinglish: hing};
    for (final g in ReplyGroup.values) {
      for (final len in ReplyLength.values) {
        for (final lang in ReplyLanguage.values) {
          // Languages without their own sample text (same and the ten newer ones) use the English sentences.
          final src = (table[lang] ?? en)[g]!;
          expect(sampleReply(g, GroupSettings(length: len, language: lang), 'Acme'), src.take(counts[len]!).join(' '), reason: '$g $len $lang');
        }
      }
    }
  });

  test('all 14 languages round trip and unknown falls back to same', () {
    expect(ReplyLanguage.values.map((l) => l.wire).toList(), [
      'same', 'en', 'hi', 'hinglish', 'mr', 'gu', 'ta', 'te', 'kn', 'ml', 'bn', 'pa', 'or', 'ur',
    ]);
    for (final l in ReplyLanguage.values) {
      final s = ReplySettings(high: GroupSettings(language: l), low: GroupSettings(language: l));
      expect(ReplySettings.fromJson(s.toJson()), s, reason: l.wire);
    }
    expect(ReplyLanguage.mr.label, 'Marathi (मराठी)');
    expect(ReplyLanguage.mr.englishName, 'Marathi');
    expect(ReplySettings.fromJson({'high': {'language': 'xx'}}).high.language, ReplyLanguage.same);
    expect(sampleReply(ReplyGroup.high, const GroupSettings(language: ReplyLanguage.ta), 'Acme'), isNotEmpty);
  });
}
