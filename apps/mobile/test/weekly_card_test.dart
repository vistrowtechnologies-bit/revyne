import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/activity/activity_screen.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/home/weekly_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

GoogleReview review(String id, {String? reply}) =>
    GoogleReview(id: id, rating: 5, comment: 'Nice', createdAt: DateTime(2026, 11, 20), reply: reply);

// Up to 7 counts as "just now" (always this calendar week, whatever day the tests run); bigger numbers are days ago.
ReviewRequest request(int daysAgo) => ReviewRequest(
    id: 'r$daysAgo',
    phone: '919800000000',
    country: 'IN',
    createdAt: DateTime.now().subtract(daysAgo <= 7 ? Duration(seconds: daysAgo) : Duration(days: daysAgo)));

Widget host({
  required bool verified,
  int unread = 0,
  Future<GoogleReviewsPage> Function()? reviews,
  Future<List<ActivityEntry>> Function()? activity,
  Future<List<ReviewRequest>> Function()? requests,
}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => Scaffold(body: ListView(children: [WeeklyTodoCard(unread: unread, verified: verified)]))),
      for (final p in ['/reviews', '/get-reviews', '/home/google', '/photos', '/posts'])
        GoRoute(path: p, builder: (_, state) => Scaffold(body: Text('went to ${state.uri}'))),
    ],
  );
  return ProviderScope(
    overrides: [
      googleReviewsProvider.overrideWith((ref) => (reviews ?? () async => const GoogleReviewsPage(reviews: []))()),
      activityProvider.overrideWith((ref) => (activity ?? () async => <ActivityEntry>[])()),
      reviewRequestsProvider.overrideWith((ref) => (requests ?? () async => <ReviewRequest>[])()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void phone(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w * 3, h * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

LinearProgressIndicator bar(WidgetTester tester, String key) => tester.widget(find.byKey(ValueKey('weekly-bar-$key')));

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('linked profile with work to do: four rows with bars and the real numbers', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      reviews: () async => GoogleReviewsPage(reviews: [review('a'), review('b'), review('c', reply: 'Thanks')]),
      activity: () async => [ActivityEntry('reply_posted', null, DateTime.now().subtract(const Duration(seconds: 1)))],
      requests: () async => [request(1), request(2), request(30)],
    ));
    await tester.pumpAndSettle();
    expect(find.text('0 of 4 done'), findsOneWidget);
    expect(find.text('Mon to Sun'), findsOneWidget);
    expect(find.text('Targets'), findsOneWidget);
    expect(find.text('Reply to reviews'), findsOneWidget);
    expect(find.text('Ask customers for reviews'), findsOneWidget);
    expect(find.text('Add a photo'), findsOneWidget);
    expect(find.text("Approve this week's post"), findsOneWidget);
    expect(find.text('1 of 3 replies this week · 2 waiting'), findsOneWidget);
    expect(find.text('2 of 5 requests sent this week'), findsOneWidget);
    expect(find.text('0 of 1 photo added this week'), findsOneWidget);
    expect(find.text('0 of 1 post approved this week'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(4));
    expect(bar(tester, 'reply').value, closeTo(1 / 3, 0.001));
    expect(bar(tester, 'ask').value, closeTo(0.4, 0.001));
    expect(bar(tester, 'photo').value, 0);
    expect(bar(tester, 'reply').minHeight, 6);
    // Order: reply, ask, photo, post.
    final ys = [for (final t in ['Reply to reviews', 'Ask customers for reviews', 'Add a photo', "Approve this week's post"]) tester.getTopLeft(find.text(t)).dy];
    expect(ys, [...ys]..sort());
    // Only the first open row keeps the strong button; the others are text buttons.
    expect(find.byType(CardActionButton), findsOneWidget);
    expect(find.widgetWithText(CardActionButton, 'Reply'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Ask'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Add'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Review'), findsOneWidget);
  });

  testWidgets('a met row shows a tick and no button; the strong button moves to the next open row', (tester) async {
    await tester.pumpWidget(host(verified: true, requests: () async => [for (var i = 0; i < 5; i++) request(1)]));
    await tester.pumpAndSettle();
    // Nothing waiting = reply done; 5 of 5 requests = ask done.
    expect(find.text('2 of 4 done'), findsOneWidget);
    expect(find.text('No reviews are waiting for a reply'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(find.byType(CardActionButton), findsOneWidget);
    expect(find.widgetWithText(CardActionButton, 'Add'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Review'), findsOneWidget);
    expect(bar(tester, 'ask').value, 1);
  });

  testWidgets('everything done: no buttons', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      requests: () async => [for (var i = 0; i < 5; i++) request(1)],
      activity: () async => [
        ActivityEntry('post_scheduled', 'update', DateTime.now().subtract(const Duration(seconds: 1))),
        ActivityEntry('photo_added', null, DateTime.now().subtract(const Duration(seconds: 2))),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.text('4 of 4 done'), findsOneWidget);
    expect(find.byType(CardActionButton), findsNothing);
    expect(find.byType(TextButton, skipOffstage: true), findsOneWidget); // only the Targets button
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));
  });

  testWidgets('unread private messages are a plain line under the list, not a row', (tester) async {
    await tester.pumpWidget(host(verified: true, unread: 2));
    await tester.pumpAndSettle();
    expect(find.text('2 unread private messages'), findsOneWidget);
    expect(find.text('Answer private messages'), findsNothing);
    expect(find.text('1 of 4 done'), findsOneWidget); // unread is not a task
    await tester.tap(find.text('2 unread private messages'));
    await tester.pumpAndSettle();
    expect(find.text('went to /reviews?tab=private'), findsOneWidget);

    await tester.pumpWidget(host(verified: true, unread: 1));
    await tester.pumpAndSettle();
    expect(find.text('1 unread private message'), findsOneWidget);

    await tester.pumpWidget(host(verified: true, unread: 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('unread private'), findsNothing);
  });

  testWidgets('buttons go to the tabs the rest of Home uses', (tester) async {
    await tester.pumpWidget(host(verified: true, reviews: () async => GoogleReviewsPage(reviews: [review('a')])));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CardActionButton, 'Reply'));
    await tester.pumpAndSettle();
    expect(find.text('went to /reviews?tab=google'), findsOneWidget);

    for (final (label, dest) in [('Ask', '/get-reviews'), ('Add', '/photos'), ('Review', '/posts')]) {
      await tester.pumpWidget(host(verified: true, reviews: () async => GoogleReviewsPage(reviews: [review('a')])));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, label));
      await tester.pumpAndSettle();
      expect(find.text('went to $dest'), findsOneWidget);
    }
  });

  testWidgets('not linked: Connect replaces reply, photo and post', (tester) async {
    await tester.pumpWidget(host(verified: false));
    await tester.pumpAndSettle();
    expect(find.text('Connect your Google profile'), findsOneWidget);
    expect(find.text('Reply to reviews'), findsNothing);
    expect(find.text('Add a photo'), findsNothing);
    expect(find.text("Approve this week's post"), findsNothing);
    expect(find.text('Ask customers for reviews'), findsOneWidget);
    expect(find.text('0 of 2 done'), findsOneWidget);
    expect(find.byKey(const ValueKey('weekly-bar-connect')), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsOneWidget); // Ask only
    await tester.tap(find.widgetWithText(CardActionButton, 'Connect'));
    await tester.pumpAndSettle();
    expect(find.text('went to /home/google'), findsOneWidget);
  });

  testWidgets('while loading it says Checking, not that nothing was done', (tester) async {
    final never = Completer<GoogleReviewsPage>();
    final neverLog = Completer<List<ActivityEntry>>();
    final neverReq = Completer<List<ReviewRequest>>();
    await tester.pumpWidget(host(verified: true, reviews: () => never.future, activity: () => neverLog.future, requests: () => neverReq.future));
    await tester.pump();
    expect(find.text('Checking your reviews…'), findsOneWidget);
    expect(find.text('Checking your requests…'), findsOneWidget);
    expect(find.text('Checking…'), findsNWidgets(2));
    expect(find.textContaining('done so far'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('0 of 1 photo added this week'), findsNothing);
  });

  testWidgets('a failed load says so instead of staying on Checking', (tester) async {
    await tester.pumpWidget(host(
      verified: true,
      reviews: () => Future<GoogleReviewsPage>.error(Exception('boom')),
      activity: () => Future<List<ActivityEntry>>.error(Exception('boom')),
      requests: () => Future<List<ReviewRequest>>.error(Exception('boom')),
    ));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your reviews"), findsOneWidget);
    expect(find.text("Couldn't load your activity"), findsNWidgets(2));
    expect(find.text("Couldn't load your requests"), findsOneWidget);
    expect(find.text('Checking your reviews…'), findsNothing);
  });

  for (final size in [const Size(360, 800), const Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}, with the Targets sheet open too', (tester) async {
      phone(tester, size.width, size.height);
      await tester.pumpWidget(host(
        verified: true,
        unread: 3,
        reviews: () async => GoogleReviewsPage(reviews: [review('a')]),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Targets'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly targets'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
