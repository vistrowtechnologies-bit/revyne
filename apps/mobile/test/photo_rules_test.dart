import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/photo_guide_sheet.dart';
import 'package:revyne_app/features/google_content/photo_rules.dart';

PhotoCheck check({String type = 'image/jpeg', int size = 200 * 1024, int w = 1000, int h = 1000}) =>
    checkPhoto(PhotoMeta(type: type, size: size, width: w, height: h));

void main() {
  test('a good photo has no errors or warnings', () {
    final r = check();
    expect(r.errors, isEmpty);
    expect(r.warnings, isEmpty);
    expect(r.ok, isTrue);
  });

  test('JPG and PNG pass, anything else is an error (case-insensitive)', () {
    expect(check(type: 'image/png').errors, isEmpty);
    expect(check(type: 'IMAGE/JPEG').errors, isEmpty);
    expect(check(type: 'image/gif').errors, ['Google accepts JPG or PNG photos only.']);
    expect(check(type: 'image/webp').errors, ['Google accepts JPG or PNG photos only.']);
    expect(check(type: '').errors, ['Google accepts JPG or PNG photos only.']);
  });

  test('5 MB exactly passes, 5 MB + 1 byte fails', () {
    expect(check(size: 5 * 1024 * 1024).errors, isEmpty);
    expect(check(size: 5 * 1024 * 1024 + 1).errors, ["This photo is 5.0 MB. Google's limit is 5 MB."]);
    expect(check(size: 7 * 1024 * 1024).errors, ["This photo is 7.0 MB. Google's limit is 5 MB."]);
  });

  test('10 KB exactly passes, 10 KB - 1 byte fails', () {
    expect(check(size: 10 * 1024).errors, isEmpty);
    expect(check(size: 10 * 1024 - 1).errors, ['This photo is only 10 KB. Google needs at least 10 KB.']);
    expect(check(size: 4 * 1024).errors, ['This photo is only 4 KB. Google needs at least 10 KB.']);
  });

  test('250 px is the minimum on either side', () {
    expect(check(w: 250, h: 250).errors, isEmpty);
    const msg = 'This photo is 249 x 800 px. Google needs at least 250 x 250 px.';
    expect(check(w: 249, h: 800).errors, [msg]);
    expect(check(w: 800, h: 249).errors, ['This photo is 800 x 249 px. Google needs at least 250 x 250 px.']);
  });

  test('under 720 px (but 250 or more) is a warning only', () {
    final r = check(w: 719, h: 1000);
    expect(r.errors, isEmpty);
    expect(r.warnings, ['This photo is 719 x 1000 px. Google recommends 720 x 720 px or more.']);
    expect(check(w: 720, h: 720).warnings, isEmpty);
  });

  test('250 x 250 passes the minimum and is only advised to grow', () {
    final r = check(w: 250, h: 250);
    expect(r.errors, isEmpty);
    expect(r.warnings, ['This photo is 250 x 250 px. Google recommends 720 x 720 px or more.']);
  });

  test('several errors are all reported', () {
    final r = check(type: 'image/gif', size: 100, w: 100, h: 100);
    expect(r.errors.length, 3);
    expect(r.warnings, isEmpty);
  });

  test('unreadable file adds its own error', () {
    final r = checkUnreadablePhoto(type: 'image/jpeg', size: 200 * 1024);
    expect(r.errors, ['This file could not be read as a photo.']);
    expect(checkUnreadablePhoto(type: 'image/gif', size: 200 * 1024).errors,
        ['Google accepts JPG or PNG photos only.', 'This file could not be read as a photo.']);
  });

  test('mimeFromName', () {
    expect(mimeFromName('a.PNG'), 'image/png');
    expect(mimeFromName('a.jpeg'), 'image/jpeg');
    expect(mimeFromName('a.heic'), isNot(anyOf('image/png', 'image/jpeg')));
  });

  test('limits and guide content match photoRules.ts / PhotoGuide.tsx', () {
    expect(PhotoLimits.minBytes, 10240);
    expect(PhotoLimits.maxBytes, 5242880);
    expect(PhotoLimits.minPx, 250);
    expect(PhotoLimits.recommendedPx, 720);
    expect(photoGuideCategories.map((c) => c.name),
        ['Exterior', 'Interior', 'Product', 'At work', 'Food and drink', 'Common areas', 'Rooms', 'Team']);
    expect(photoGuideCategories.where((c) => c.min == 'At least 3').length, 7);
    expect(photoGuideCategories.firstWhere((c) => c.name == 'Common areas').min, 'At least 1 each');
    expect(photoGuideAvoid.length, 8);
    expect(photoReminders.length, 2);
  });

  testWidgets('guide sheet shows every type, its minimum, the avoid list and the file rule', (tester) async {
    tester.view.physicalSize = const Size(900, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(home: Scaffold(body: Builder(builder: (context) => TextButton(onPressed: () => showPhotoGuide(context), child: const Text('open'))))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('What to upload?'), findsOneWidget);
    for (final c in photoGuideCategories) {
      expect(find.text(c.name), findsOneWidget);
      expect(find.text(c.tip), findsWidgets);
    }
    expect(find.text('At least 1 each'), findsOneWidget);
    expect(find.text('Avoid'), findsOneWidget);
    expect(find.text(photoGuideAvoid.first), findsOneWidget);
    expect(find.text(photoGuideFileRule), findsOneWidget);
    expect(find.byIcon(Icons.edit_square), findsNothing);
  });
}
