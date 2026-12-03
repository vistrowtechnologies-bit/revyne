import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/charts.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_inbox.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';

Map<String, dynamic> review(String id, int rating, {bool replied = false, int daysAgo = 1}) => {
      'id': id,
      'reviewer': 'Person $id',
      'rating': rating,
      'comment': 'Comment $id',
      'createdAt': DateTime.now().subtract(Duration(days: daysAgo)).toUtc().toIso8601String(),
      'reply': replied ? {'comment': 'Thanks $id', 'updatedAt': DateTime.now().toUtc().toIso8601String()} : null,
    };

// 5 loaded: needs reply = a(5), c(5), e(1); replied = b(5), d(3).
GoogleReviewsPage page({String? next}) => GoogleReviewsPage.fromJson({
      'reviews': [
        review('a', 5),
        review('b', 5, replied: true, daysAgo: 9),
        review('c', 5, daysAgo: 16),
        review('d', 3, replied: true, daysAgo: 23),
        review('e', 1, daysAgo: 30),
      ],
      'averageRating': 3.8,
      'totalReviewCount': 40,
      'nextPageToken': next,
    });

Future<void> pump(WidgetTester tester, GoogleReviewsPage p) async {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [googleReviewsProvider.overrideWith((ref) async => p)],
    child: const MaterialApp(home: Scaffold(body: GoogleReviewsInbox())),
  ));
  await tester.pumpAndSettle();
}

Future<void> pickStars(WidgetTester tester, String current, String choice) async {
  await tester.tap(find.text(current));
  await tester.pumpAndSettle();
  await tester.tap(find.text(choice));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('chips show counts over the loaded reviews and keep existing inbox content', (tester) async {
    await pump(tester, page());
    expect(find.text('All · 5'), findsOneWidget);
    expect(find.text('Needs reply · 3'), findsOneWidget);
    expect(find.text('Replied · 2'), findsOneWidget);
    expect(find.text('YOUR REPLY'), findsNWidgets(2));
    expect(find.text('Person a'), findsOneWidget);
  });

  testWidgets('Needs reply and Replied chips filter the list', (tester) async {
    await pump(tester, page());
    await tester.tap(find.text('Needs reply · 3'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR REPLY'), findsNothing);
    expect(find.text('Person a'), findsOneWidget);
    expect(find.text('Person b'), findsNothing);
    await tester.tap(find.text('Replied · 2'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR REPLY'), findsNWidgets(2));
    expect(find.text('Person a'), findsNothing);
    await tester.tap(find.text('All · 5'));
    await tester.pumpAndSettle();
    expect(find.text('Person a'), findsOneWidget);
    expect(find.text('Person b'), findsOneWidget);
  });

  testWidgets('star filter has a star icon, the six choices, and filters', (tester) async {
    await pump(tester, page());
    expect(find.text('All ratings'), findsOneWidget);
    expect(find.descendant(of: find.bySemanticsLabel(RegExp('Rating: All ratings')), matching: find.byIcon(Icons.star_rounded)), findsOneWidget);
    await tester.tap(find.text('All ratings'));
    await tester.pumpAndSettle();
    for (final l in ['Rating', '5 stars', '4 stars', '3 stars', '2 stars', '1 star']) {
      expect(find.text(l), findsOneWidget);
    }
    await tester.tap(find.text('3 stars'));
    await tester.pumpAndSettle();
    expect(find.text('Person d'), findsOneWidget);
    expect(find.text('Person a'), findsNothing);
    // Counts stay over everything loaded, not the filtered view.
    expect(find.text('All · 5'), findsOneWidget);
  });

  testWidgets('the two filters combine', (tester) async {
    await pump(tester, page());
    await tester.tap(find.text('Needs reply · 3'));
    await tester.pumpAndSettle();
    await pickStars(tester, 'All ratings', '5 stars');
    expect(find.text('Person a'), findsOneWidget);
    expect(find.text('Person c'), findsOneWidget);
    expect(find.text('Person e'), findsNothing); // needs reply but 1 star
    expect(find.text('Person b'), findsNothing); // 5 stars but replied
  });

  testWidgets('empty combination shows No reviews match with the hint', (tester) async {
    await pump(tester, page());
    await tester.tap(find.text('Replied · 2'));
    await tester.pumpAndSettle();
    await pickStars(tester, 'All ratings', '1 star'); // no replied 1-star review
    expect(find.text('No reviews match'), findsOneWidget);
    expect(find.text('Try another filter. Only the reviews loaded here are searched.'), findsOneWidget);
    expect(find.text('Person e'), findsNothing);
    // Filters stay visible so the owner can change them.
    expect(find.text('All · 5'), findsOneWidget);
  });

  testWidgets('needs reply with every review replied keeps All caught up', (tester) async {
    final p = GoogleReviewsPage.fromJson({
      'reviews': [review('a', 5, replied: true)],
      'averageRating': 5.0,
      'totalReviewCount': 1,
    });
    await pump(tester, p);
    await tester.tap(find.text('Needs reply · 0'));
    await tester.pumpAndSettle();
    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgets('weekly bars sit inside the rating card with a summarising semantics label', (tester) async {
    final h = tester.ensureSemantics();
    await pump(tester, page());
    expect(find.text('Reviews per week (last 8 weeks)'), findsOneWidget);
    final bars = find.byType(HeroBars);
    expect(bars, findsOneWidget);
    expect(find.descendant(of: find.byType(GoogleRatingSummary), matching: bars), findsOneWidget);
    final w = tester.widget<HeroBars>(bars);
    expect(w.points.length, 8);
    expect(w.points.fold<int>(0, (s, p) => s + p.value), 5);
    expect(w.labels!.length, 8);
    expect(RegExp(r'^\d{1,2}/\d{1,2}$').hasMatch(w.labels!.last), isTrue);
    expect(w.points.last.title, startsWith('Week of '));
    expect(find.bySemanticsLabel(RegExp('^Google reviews per week')), findsOneWidget);
    h.dispose();
  });

  testWidgets('with more pages, weeks older than the oldest loaded review are left out', (tester) async {
    await pump(tester, page(next: 'tok'));
    final w = tester.widget<HeroBars>(find.byType(HeroBars));
    // Oldest loaded is 30 days back, so 8 weeks (56 days) cannot all be complete.
    expect(w.points.length, lessThan(8));
    expect(find.textContaining('weeks loaded'), findsOneWidget);
  });

  testWidgets('no bars when fewer than two weeks can be shown', (tester) async {
    final p = GoogleReviewsPage.fromJson({
      'reviews': [review('a', 5, daysAgo: 0)],
      'averageRating': 5.0,
      'totalReviewCount': 50,
      'nextPageToken': 'tok',
    });
    await pump(tester, p);
    expect(find.byType(HeroBars), findsNothing);
    expect(find.text('Person a'), findsOneWidget);
  });
}
