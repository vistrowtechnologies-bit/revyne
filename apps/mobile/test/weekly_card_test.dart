import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/features/activity/activity_screen.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/home/dashboard.dart';
import 'package:revyne_app/features/home/weekly_card.dart';

GoogleReview review(String id, {String? reply}) =>
    GoogleReview(id: id, rating: 5, comment: 'Nice', createdAt: DateTime(2026, 11, 20), reply: reply);

Widget host({
  required bool verified,
  DashboardStats stats = const DashboardStats(),
  Future<GoogleReviewsPage> Function()? reviews,
  Future<List<ActivityEntry>> Function()? activity,
}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => Scaffold(body: ListView(children: [WeeklyTodoCard(stats: stats, verified: verified)]))),
      for (final p in ['/reviews', '/get-reviews', '/google'])
        GoRoute(path: p, builder: (_, state) => Scaffold(body: Text('went to ${state.uri}'))),
    ],
  );
  return ProviderScope(
    overrides: [
      googleReviewsProvider.overrideWith((ref) => (reviews ?? () async => const GoogleReviewsPage(reviews: []))()),
      activityProvider.overrideWith((ref) => (activity ?? () async => <ActivityEntry>[])()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets('linked profile with work to do: shows five tasks and the real numbers', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      stats: const DashboardStats(unreadFeedback: 0, visits7d: 0),
      reviews: () async => GoogleReviewsPage(reviews: [review('a'), review('b'), review('c', reply: 'Thanks')]),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 of 5 done'), findsOneWidget); // only "no unread messages" is done
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('2 waiting for your reply'), findsOneWidget);
    expect(find.text('No post in the last 7 days'), findsOneWidget);
    expect(find.text('No new photo in the last 7 days'), findsOneWidget);
    expect(find.text('No unread messages'), findsOneWidget);
    expect(find.text('No review-page visits in the last 7 days'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Reply'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Create'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Share'), findsOneWidget);
  });

  testWidgets('a finished task shows a tick and no button', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      stats: const DashboardStats(unreadFeedback: 0, visits7d: 4),
      reviews: () async => GoogleReviewsPage(reviews: [review('c', reply: 'Thanks')]),
      activity: () async => [
        ActivityEntry('post_created', null, DateTime.now().subtract(const Duration(days: 1))),
        ActivityEntry('photo_added', null, DateTime.now().subtract(const Duration(days: 2))),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.text('5 of 5 done'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(5));
  });

  testWidgets('buttons go to the same places the rest of Home uses', (tester) async {
    await tester.pumpWidget(host(verified: true, stats: const DashboardStats(unreadFeedback: 3), reviews: () async => GoogleReviewsPage(reviews: [review('a')])));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Reply'));
    await tester.pumpAndSettle();
    expect(find.text('went to /reviews?tab=google'), findsOneWidget);

    await tester.pumpWidget(host(verified: true, stats: const DashboardStats(unreadFeedback: 3)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Open'));
    await tester.pumpAndSettle();
    expect(find.text('went to /reviews?tab=private'), findsOneWidget);

    await tester.pumpWidget(host(verified: true));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Share'));
    await tester.pumpAndSettle();
    expect(find.text('went to /get-reviews'), findsOneWidget);

    await tester.pumpWidget(host(verified: true));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.text('went to /google'), findsOneWidget);
  });

  testWidgets('not linked: Connect replaces the three Google tasks', (tester) async {
    await tester.pumpWidget(host(verified: false));
    await tester.pumpAndSettle();
    expect(find.text('Connect your Google profile'), findsOneWidget);
    expect(find.text('Reply to Google reviews'), findsNothing);
    expect(find.text('Post on Google'), findsNothing);
    expect(find.text('Add a photo'), findsNothing);
    expect(find.text('Answer private messages'), findsOneWidget);
    expect(find.text('Ask customers for reviews'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Connect'));
    await tester.pumpAndSettle();
    expect(find.text('went to /google'), findsOneWidget);
  });

  testWidgets('while loading it says it is checking, not that nothing was done', (tester) async {
    final never = Completer<GoogleReviewsPage>();
    final neverLog = Completer<List<ActivityEntry>>();
    await tester.pumpWidget(host(verified: true, reviews: () => never.future, activity: () => neverLog.future));
    await tester.pump();
    expect(find.text('Checking your reviews…'), findsOneWidget);
    expect(find.text('Checking your activity…'), findsNWidgets(2));
    expect(find.textContaining('done so far'), findsOneWidget);
    expect(find.text('No post in the last 7 days'), findsNothing);
  });

  testWidgets('a failed load says so instead of staying on "Checking…"', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      reviews: () => Future<GoogleReviewsPage>.error(Exception('boom')),
      activity: () => Future<List<ActivityEntry>>.error(Exception('boom')),
    ));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your reviews"), findsOneWidget);
    expect(find.text("Couldn't load your activity"), findsNWidgets(2));
    expect(find.text('Checking your reviews…'), findsNothing);
  });
}
