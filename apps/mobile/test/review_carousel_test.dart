import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/theme/tokens.dart';
import 'package:revyne_app/core/widgets/charts.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_inbox.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';

Map<String, dynamic> review(String id, int rating, int daysAgo) => {
  'id': id,
  'reviewer': 'Person $id',
  'rating': rating,
  'comment': 'Comment $id',
  'createdAt': DateTime.now()
      .subtract(Duration(days: daysAgo))
      .toUtc()
      .toIso8601String(),
  'reply': null,
};

GoogleReviewsPage pageOf({
  int total = 12,
  double? avg = 4.3,
  List<Map<String, dynamic>>? reviews,
  String? next,
}) => GoogleReviewsPage.fromJson({
  'nextPageToken': next,
  'reviews':
      reviews ?? [review('a', 5, 1), review('b', 4, 9), review('c', 5, 16)],
  'averageRating': avg,
  'totalReviewCount': total,
});

Future<void> pump(WidgetTester tester, dynamic override) async {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [override as dynamic],
      child: const MaterialApp(home: Scaffold(body: GoogleReviewsInbox())),
    ),
  );
}

Color dotColor(WidgetTester tester, int i) {
  final c = tester.widget<AnimatedContainer>(
    find.byKey(ValueKey('review-carousel-dot-$i')),
  );
  return (c.decoration! as BoxDecoration).color!;
}

void main() {
  Future<void> load(WidgetTester tester, GoogleReviewsPage p) async {
    await pump(tester, googleReviewsProvider.overrideWith((ref) async => p));
    await tester.pumpAndSettle();
  }

  testWidgets('two pages, two dots, active dot follows the swipe', (
    tester,
  ) async {
    await load(tester, pageOf());
    expect(find.byType(GoogleRatingSummary), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(
      tester
          .widget<PageView>(find.byType(PageView))
          .childrenDelegate
          .estimatedChildCount,
      2,
    );
    expect(find.byKey(const ValueKey('review-carousel-dot-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-carousel-dot-1')), findsOneWidget);
    expect(dotColor(tester, 0), AppColors.primary);
    expect(dotColor(tester, 1), isNot(AppColors.primary));
    expect(find.byType(HeroBars), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(dotColor(tester, 1), AppColors.primary);
    expect(dotColor(tester, 0), isNot(AppColors.primary));
    expect(find.byType(HeroBars), findsNothing);

    await tester.drag(find.byType(PageView), const Offset(700, 0));
    await tester.pumpAndSettle();
    expect(dotColor(tester, 0), AppColors.primary);
  });

  testWidgets('page 2 shows the real rating and plural count', (tester) async {
    await load(tester, pageOf());
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(find.text('4.3'), findsOneWidget);
    expect(find.text('Based on 12 ratings'), findsOneWidget);
  });

  testWidgets('page 2 shows the trust line in caption size', (tester) async {
    await load(tester, pageOf());
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    final t = tester.widget<Text>(find.text('Read live from your Google profile'));
    expect(t.style?.fontSize, AppFont.caption);
  });

  testWidgets('page 2 says "1 rating" for a single rating', (tester) async {
    await load(
      tester,
      pageOf(total: 1, avg: 5.0, reviews: [review('a', 5, 1)]),
    );
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(find.text('5.0'), findsOneWidget);
    expect(find.text('Based on 1 rating'), findsOneWidget);
  });

  testWidgets('both pages are the same height', (tester) async {
    await load(tester, pageOf());
    final h0 = tester.getSize(find.byType(PageView)).height;
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PageView)).height, h0);
  });

  testWidgets('loading and error states do not crash', (tester) async {
    await pump(
      tester,
      googleReviewsProvider.overrideWith(
        (ref) => Future<GoogleReviewsPage>.delayed(
          const Duration(seconds: 5),
          pageOf,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(GoogleRatingSummary), findsNothing);
    await tester.pump(const Duration(seconds: 6));

    await tester.pumpWidget(const SizedBox());
    await pump(
      tester,
      googleReviewsProvider.overrideWith(
        (ref) async => throw Exception('boom'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GoogleRatingSummary), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty data shows the empty state without a carousel', (
    tester,
  ) async {
    await load(tester, pageOf(total: 0, avg: null, reviews: []));
    expect(find.text('No Google reviews yet'), findsOneWidget);
    expect(find.byType(GoogleRatingSummary), findsNothing);
  });

  testWidgets(
    'a rating with no average shows a dash, and few weeks shows a hint on page 1',
    (tester) async {
      await load(
        tester,
        pageOf(total: 1, avg: null, reviews: [review('a', 5, 0)], next: 'tok'),
      );
      expect(
        find.textContaining('Reviews per week will show here'),
        findsOneWidget,
      );
      await tester.drag(find.byType(PageView), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text('–'), findsOneWidget);
    },
  );
}
