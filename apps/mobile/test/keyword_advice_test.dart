import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/skeleton.dart';
import 'package:revyne_app/core/theme/theme.dart';
import 'package:revyne_app/features/insights/keyword_advice.dart';

Future<void> loadAppFont() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}


KeywordGap gap(String kw, {int? count, int? below, String missing = 'both', String reason = 'Not written anywhere yet.'}) =>
    KeywordGap(keyword: kw, count: count, below: below, missing: missing, reason: reason);

Widget host(Future<KeywordAdvice> Function() load) => ProviderScope(
      overrides: [keywordAdviceProvider.overrideWith((ref) => load())],
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: KeywordAdviceSection()))),
    );

void main() {
  group('fromJson', () {
    test('exact count', () {
      final g = KeywordGap.fromJson({'keyword': 'cafe', 'count': 120, 'below': null, 'missing': 'both', 'reason': 'r'});
      expect(g.count, 120);
      expect(g.below, isNull);
      expect(keywordSeen(g), 'Google: 120');
    });

    test('below only', () {
      final g = KeywordGap.fromJson({'keyword': 'cafe', 'count': null, 'below': 15, 'missing': 'posts'});
      expect(g.count, isNull);
      expect(g.below, 15);
      expect(keywordSeen(g), 'Google: < 15');
    });

    test('missing fields do not throw', () {
      final g = KeywordGap.fromJson({});
      expect(g.keyword, '');
      expect(keywordSeen(g), '');
      final a = KeywordAdvice.fromJson({'status': 'ok'});
      expect(a.gaps, isEmpty);
      expect(a.keywordsSeen, 0);
      expect(a.postsChecked, isNull);
      expect(a.descriptionEmpty, false);
    });

    test('advice parses gaps and flags', () {
      final a = KeywordAdvice.fromJson({
        'gaps': [
          {'keyword': 'a', 'count': 3, 'missing': 'description'},
        ],
        'covered': [
          {'keyword': 'b', 'count': 9},
          'legacy',
        ],
        'skippedBrand': ['c'],
        'descriptionEmpty': true,
        'postsChecked': 4,
        'keywordsSeen': 7,
      });
      expect(a.gaps.single.keyword, 'a');
      expect(a.covered.map((c) => c.keyword), ['b', 'legacy']);
      expect(a.covered.first.count, 9);
      expect(a.covered.every((c) => c.inDescription && c.inPosts), isTrue);
      expect(a.skippedBrand, ['c']);
      expect(a.descriptionEmpty, true);
      expect(a.postsChecked, 4);
      expect(a.keywordsSeen, 7);
    });
  });

  test('keywordWhere', () {
    expect(keywordWhere(gap('x', missing: 'both')), 'Not in description or posts');
    expect(keywordWhere(gap('x', missing: 'description')), 'Not in description');
    expect(keywordWhere(gap('x', missing: 'posts')), 'Not in recent posts');
  });

  testWidgets('loading shows a skeleton', (tester) async {
    final c = Completer<KeywordAdvice>();
    await tester.pumpWidget(host(() => c.future));
    await tester.pump();
    expect(find.text('KEYWORDS TO USE'), findsOneWidget);
    expect(find.byType(SkeletonPulse), findsOneWidget);
    expect(find.text('Nothing missing.'), findsNothing);
  });

  testWidgets('error shows the message and Try again reloads', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(() async {
      calls++;
      if (calls == 1) throw const KeywordAdviceException('Google access expired. Please connect your Google profile again.');
      return const KeywordAdvice(keywordsSeen: 3);
    }));
    await tester.pumpAndSettle();
    expect(find.text('Google access expired. Please connect your Google profile again.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Nothing missing.'), findsOneWidget);
  });

  testWidgets('not linked shows the link note', (tester) async {
    await tester.pumpWidget(host(() async => throw const KeywordAdviceException('Link your Google Business Profile first.', block: KeywordsBlock.notLinked)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Link your Google profile'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('nothing missing', (tester) async {
    await tester.pumpWidget(host(() async => const KeywordAdvice(keywordsSeen: 5, postsChecked: 3)));
    await tester.pumpAndSettle();
    expect(find.text('Nothing missing.'), findsOneWidget);
    expect(find.text('Every search term Google showed appears in your description and in a recent post.'), findsOneWidget);
    expect(find.textContaining('Google gives keyword hints, not rankings'), findsOneWidget);
  });

  testWidgets('gap list shows keyword, count, where, reason and button', (tester) async {
    await tester.pumpWidget(host(() async => KeywordAdvice(
          keywordsSeen: 5,
          postsChecked: 3,
          gaps: [gap('best cafe', count: 120), gap('brunch', below: 15, missing: 'posts', reason: 'Not in a recent post.')],
        )));
    await tester.pumpAndSettle();
    expect(find.text('best cafe'), findsOneWidget);
    expect(find.text('Google: 120'), findsOneWidget);
    expect(find.text('brunch'), findsOneWidget);
    expect(find.text('Google: < 15'), findsOneWidget);
    expect(find.text('Not in a recent post.'), findsOneWidget);
    expect(find.text('Write a post about this'), findsNWidgets(2));
    expect(find.text('Nothing missing.'), findsNothing);
  });

  testWidgets('empty description note', (tester) async {
    await tester.pumpWidget(host(() async => KeywordAdvice(keywordsSeen: 2, postsChecked: 1, descriptionEmpty: true, gaps: [gap('x', count: 1)])));
    await tester.pumpAndSettle();
    expect(find.text('Your Google description is empty, so every term counts as missing from it.'), findsOneWidget);
    expect(find.textContaining('could not read your recent posts'), findsNothing);
  });

  testWidgets('posts unreadable note', (tester) async {
    await tester.pumpWidget(host(() async => KeywordAdvice(keywordsSeen: 2, gaps: [gap('x', count: 1)])));
    await tester.pumpAndSettle();
    expect(find.text('RevYne could not read your recent posts just now, so post checks may be wrong.'), findsOneWidget);
  });

  testWidgets('keywordsSeen 0 shows the nothing-to-compare note', (tester) async {
    await tester.pumpWidget(host(() async => const KeywordAdvice(keywordsSeen: 0, postsChecked: 2)));
    await tester.pumpAndSettle();
    expect(find.text('Google has not shown search terms for your profile yet, so there is nothing to compare.'), findsOneWidget);
    expect(find.text('Nothing missing.'), findsNothing);
  });

  testWidgets('every term is listed: missing first with dashes, covered with ticks and no button', (tester) async {
    await tester.pumpWidget(host(() async => KeywordAdvice(
          keywordsSeen: 3,
          postsChecked: 2,
          gaps: [
            KeywordGap(keyword: 'only posts', count: 40, inDescription: false, inPosts: true, missing: 'description', reason: 'r'),
          ],
          covered: const [KeywordGap(keyword: 'all good', below: 15, inDescription: true, inPosts: true)],
          skippedBrand: const ['swamy kripa', 'swamy kripa hyderabad'],
        )));
    await tester.pumpAndSettle();
    expect(find.text('only posts'), findsOneWidget);
    expect(find.text('all good'), findsOneWidget);
    expect(find.text('Google: 40'), findsOneWidget);
    expect(find.text('Google: < 15'), findsOneWidget);
    expect(find.text('In your description'), findsNWidgets(2));
    expect(find.text('In your recent posts'), findsNWidgets(2));
    // Row 1 (missing): description dash, posts tick. Row 2 (covered): two ticks.
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(3));
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
    expect(tester.getTopLeft(find.text('only posts')).dy, lessThan(tester.getTopLeft(find.text('all good')).dy));
    expect(find.text('Write a post about this'), findsOneWidget);
    expect(find.text('Your business name searches are left out: swamy kripa, swamy kripa hyderabad'), findsOneWidget);
    expect(find.text('Nothing missing.'), findsNothing);
  });

  testWidgets('no brand line when nothing was skipped', (tester) async {
    await tester.pumpWidget(host(() async => KeywordAdvice(keywordsSeen: 1, postsChecked: 1, gaps: [gap('x', count: 1)])));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('keywords-brand-line')), findsNothing);
  });

  testWidgets('empty gaps shows Nothing missing and still lists the covered terms', (tester) async {
    await tester.pumpWidget(host(() async => const KeywordAdvice(
          keywordsSeen: 2,
          postsChecked: 2,
          covered: [KeywordGap(keyword: 'grills', count: 8, inDescription: true, inPosts: true)],
        )));
    await tester.pumpAndSettle();
    expect(find.text('Nothing missing.'), findsOneWidget);
    expect(find.text('grills'), findsOneWidget);
    expect(find.text('Google: 8'), findsOneWidget);
    expect(find.text('Write a post about this'), findsNothing);
  });

  for (final size in const [Size(360, 800), Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} and text scale 1.3', (tester) async {
      await loadAppFont();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          keywordAdviceProvider.overrideWith((ref) async => KeywordAdvice(
                keywordsSeen: 3,
                postsChecked: 2,
                gaps: [gap('stainless steel staircase railing', count: 120)],
                covered: const [KeywordGap(keyword: 'gate fabricator near me', below: 15, inDescription: true, inPosts: true)],
                skippedBrand: const ['swamy kripa fabrication and interiors'],
              )),
        ],
        child: MaterialApp(
          theme: RevyneTheme.light(),
          builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: c!),
          home: const Scaffold(body: SingleChildScrollView(child: KeywordAdviceSection())),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
