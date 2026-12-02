import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/i18n/strings_web_en.dart';
import 'package:revyne_app/core/i18n/strings_web_hi.dart';
import 'package:revyne_app/core/i18n/app_language.dart';
import 'package:revyne_app/core/i18n/strings_en.dart';
import 'package:revyne_app/core/i18n/strings_hi.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('translate', () {
    test('English and Hindi values', () {
      expect(translate(AppLanguage.en, 'nav.home'), 'Home');
      expect(translate(AppLanguage.hi, 'nav.home'), 'होम');
      expect(translate(AppLanguage.hi, 'account.appLanguage'), 'ऐप की भाषा');
    });

    test('a key only in the web dictionary resolves in Hindi from the web draft, and in English', () {
      expect(stringsHi.containsKey('nav.sub.account'), isFalse);
      expect(webStringsHi.containsKey('nav.sub.account'), isTrue);
      expect(translate(AppLanguage.hi, 'nav.sub.account'), webStringsHi['nav.sub.account']);
      expect(translate(AppLanguage.en, 'nav.sub.account'), 'Photo, theme, help');
    });

    test('a key missing everywhere returns the key itself', () {
      expect(translate(AppLanguage.en, 'no.such.key'), 'no.such.key');
      expect(translate(AppLanguage.hi, 'no.such.key'), 'no.such.key');
    });

    test('{name} placeholders are replaced; unknown ones are kept', () {
      expect(translate(AppLanguage.en, 'nav.newBadge', args: {'n': '3'}), '3 new');
      expect(translate(AppLanguage.hi, 'nav.newBadge', args: {'n': '3'}), '3 नए');
      expect(translate(AppLanguage.en, 'nav.newBadge'), '{n} new');
      expect(translate(AppLanguage.en, 'nav.newBadge', args: {'x': '1'}), '{n} new');
    });

    test('every Hindi key exists in English', () {
      final missing = stringsHi.keys.where((k) => !stringsEn.containsKey(k)).toList();
      expect(missing, isEmpty, reason: 'Hindi keys with no English source');
    });

    test('every id used with tr/trWatch in lib exists in English', () {
      final used = RegExp(r"\btr(?:Watch)?\(\s*ref,\s*'([\w.]+)'");
      final missing = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        for (final m in used.allMatches(f.readAsStringSync())) {
          if (!stringsEn.containsKey(m[1]) && !webStringsEn.containsKey(m[1])) missing.add('${f.path}: ${m[1]}');
        }
      }
      expect(missing, isEmpty);
    });

    test('Reviews, Posts, Photos and Get Reviews ids translate, English unchanged', () {
      expect(translate(AppLanguage.en, 'home.askForReviews'), 'Ask for reviews');
      expect(translate(AppLanguage.hi, 'home.askForReviews'), 'रिव्यू माँगें');
      expect(translate(AppLanguage.en, 'common.ratingOnly'), 'Rating only — no written review.');
      expect(translate(AppLanguage.hi, 'nav.getReviews'), 'रिव्यू पाएँ');
      expect(translate(AppLanguage.hi, 'title.createPost'), 'पोस्ट बनाएँ');
    });

    test('English keys without Hindi are reported, not failed', () {
      final untranslated = stringsEn.keys.where((k) => !stringsHi.containsKey(k)).toList();
      // ignore: avoid_print
      print('Keys still English-only in Hindi (${untranslated.length}): $untranslated');
      expect(untranslated.every(stringsEn.containsKey), isTrue);
    });

    test('labels and codes', () {
      expect(AppLanguage.en.label, 'English');
      expect(AppLanguage.hi.label, 'Hindi (beta)');
      expect(AppLanguage.fromCode('hi'), AppLanguage.hi);
      expect(AppLanguage.fromCode('xx'), AppLanguage.en);
      expect(AppLanguage.fromCode(null), AppLanguage.en);
    });

    test('greeting keys follow the hour and switch language', () {
      expect(translate(AppLanguage.en, greetingKey(DateTime(2026, 11, 4, 9))), 'Good morning');
      expect(translate(AppLanguage.en, greetingKey(DateTime(2026, 11, 4, 14))), 'Good afternoon');
      expect(translate(AppLanguage.en, greetingKey(DateTime(2026, 11, 4, 20))), 'Good evening');
      expect(translate(AppLanguage.hi, greetingKey(DateTime(2026, 11, 4, 9))), 'सुप्रभात');
      expect(translate(AppLanguage.hi, greetingKey(DateTime(2026, 11, 4, 14))), 'नमस्कार');
      expect(translate(AppLanguage.hi, greetingKey(DateTime(2026, 11, 4, 20))), 'शुभ संध्या');
    });
  });

  group('appLanguageProvider', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('defaults to English and saves a choice on the device', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(appLanguageProvider), AppLanguage.en);
      await c.read(appLanguageProvider.notifier).set(AppLanguage.hi);
      expect(c.read(appLanguageProvider), AppLanguage.hi);
      expect((await SharedPreferences.getInstance()).getString('app_language'), 'hi');
    });

    test('loads the saved language on start', () async {
      SharedPreferences.setMockInitialValues({'app_language': 'hi'});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(appLanguageProvider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(c.read(appLanguageProvider), AppLanguage.hi);
    });

    testWidgets('tr and trWatch read the current language', (tester) async {
      String read = '';
      String watched = '';
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(home: Consumer(builder: (context, ref, _) {
          read = tr(ref, 'nav.posts');
          watched = trWatch(ref, 'nav.photos');
          return TextButton(onPressed: () => ref.read(appLanguageProvider.notifier).set(AppLanguage.hi), child: const Text('go'));
        })),
      ));
      expect((read, watched), ('Posts', 'Photos'));
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(watched, 'फ़ोटो', reason: 'trWatch rebuilds on a change');
      expect(read, 'पोस्ट');
    });
  });
}

