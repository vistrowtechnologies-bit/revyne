import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/photos/photo_categories.dart';

GbpPhoto p(String? c, [String n = 'x']) => GbpPhoto(name: '$c-$n', url: 'u', category: c);

void main() {
  test('every Google category string maps to its tab', () {
    expect(tabForGoogleCategory('COVER'), PhotoTab.cover);
    expect(tabForGoogleCategory('LOGO'), PhotoTab.logo);
    expect(tabForGoogleCategory('PROFILE'), PhotoTab.logo);
    expect(tabForGoogleCategory('EXTERIOR'), PhotoTab.outside);
    expect(tabForGoogleCategory('INTERIOR'), PhotoTab.inside);
    expect(tabForGoogleCategory('PRODUCT'), PhotoTab.products);
    expect(tabForGoogleCategory('AT_WORK'), PhotoTab.atWork);
    expect(tabForGoogleCategory('TEAMS'), PhotoTab.team);
  });

  test('ADDITIONAL, null and unknown are Other', () {
    for (final c in ['ADDITIONAL', null, 'FOOD_AND_DRINK', 'WHATEVER']) {
      expect(tabForGoogleCategory(c), PhotoTab.other);
    }
  });

  test('targets: 1 for cover and logo, 3 for the rest, none for Other and All', () {
    expect(PhotoTab.cover.target, 1);
    expect(PhotoTab.logo.target, 1);
    for (final t in [PhotoTab.outside, PhotoTab.inside, PhotoTab.products, PhotoTab.atWork, PhotoTab.team]) {
      expect(t.target, 3);
    }
    expect(PhotoTab.other.hasTarget, isFalse);
    expect(PhotoTab.all.hasTarget, isFalse);
  });

  test('only the seven accepted categories can be uploaded', () {
    expect(PhotoTab.values.where((t) => t.uploadCategory != null).length, 7);
    expect(PhotoTab.other.uploadCategory, isNull);
  });

  test('grouping and counts; tick at the target', () {
    final g = PhotoGroups.from([p('EXTERIOR', '1'), p('EXTERIOR', '2'), p('EXTERIOR', '3'), p('LOGO'), p('PROFILE'), p('ADDITIONAL'), p(null)]);
    expect(g.count(PhotoTab.all), 7);
    expect(g.count(PhotoTab.outside), 3);
    expect(g.count(PhotoTab.logo), 2);
    expect(g.count(PhotoTab.other), 2);
    expect(g.done(PhotoTab.outside), isTrue);
    expect(g.done(PhotoTab.logo), isTrue);
    expect(g.done(PhotoTab.inside), isFalse);
    expect(g.done(PhotoTab.other), isFalse);
    expect(g.done(PhotoTab.all), isFalse);
    expect(progressLabel(g, PhotoTab.outside), '3 of 3');
    expect(progressLabel(g, PhotoTab.inside), '0 of 3');
    expect(progressLabel(g, PhotoTab.other), '2');
  });

  test('two of three is not done', () {
    final g = PhotoGroups.from([p('TEAMS', '1'), p('TEAMS', '2')]);
    expect(g.done(PhotoTab.team), isFalse);
    expect(progressLabel(g, PhotoTab.team), '2 of 3');
  });

  group('loadAllPhotos', () {
    test('follows tokens until null', () async {
      final tokens = <String?>[];
      final out = await loadAllPhotos(({String? pageToken}) async {
        tokens.add(pageToken);
        return switch (pageToken) {
          null => PhotoPage([p('COVER', 'a')], 3, 't1'),
          't1' => PhotoPage([p('LOGO', 'b')], 3, 't2'),
          _ => PhotoPage([p('TEAMS', 'c')], 3),
        };
      });
      expect(out.length, 3);
      expect(tokens, [null, 't1', 't2']);
    });

    test('stops at 10 pages', () async {
      var calls = 0;
      final out = await loadAllPhotos(({String? pageToken}) async {
        calls++;
        return PhotoPage([p('COVER', '$calls')], 99, 'next$calls');
      });
      expect(calls, 10);
      expect(out.length, 10);
    });

    test('stops if the token repeats', () async {
      var calls = 0;
      await loadAllPhotos(({String? pageToken}) async {
        calls++;
        return PhotoPage(const [], 0, 'same');
      });
      expect(calls, 2);
    });
  });
}
