import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/features/activity/activity_screen.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/home/weekly_card.dart';
import 'package:revyne_app/features/home/weekly_sheet.dart';
import 'package:revyne_app/features/home/progress_strip.dart';
import 'package:revyne_app/features/home/weekly.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Wednesday 25 Nov 2026; its Monday is 23 Nov.
final wed = DateTime(2026, 11, 25, 10);

void main() {
  test('mondayOf gives the Monday of the week as yyyy-mm-dd', () {
    expect(mondayOf(wed), '2026-11-23');
    expect(mondayOf(DateTime(2026, 11, 23)), '2026-11-23');
    expect(mondayOf(DateTime(2026, 11, 29, 23, 59)), '2026-11-23'); // Sunday
    expect(mondayOf(DateTime(2026, 11, 30)), '2026-11-30');
    expect(mondayOf(DateTime(2026, 1, 1)), '2025-12-29'); // across a year end
  });

  test('mondayOf uses calendar days (DST-sensitive: US spring forward 2026-03-08, Wed 11 Mar)', () {
    // In zones with a spring-forward change that week, subtracting 2 x 24 h from
    // Wed 00:00 lands on Sunday 23:00; plain DateTime values keep this zone-agnostic.
    expect(mondayOf(DateTime(2026, 3, 11)), '2026-03-09');
    expect(mondayOf(DateTime(2026, 3, 8, 12)), '2026-03-02');
    expect(mondayOf(DateTime(2026, 11, 4)), '2026-11-02'); // fall back week (US 1 Nov)
  });

  group('progressStripVisible', () {
    test('shows with real progress', () {
      expect(progressStripVisible(const WeeklyProgress(3, 4, false), hiddenWeek: null, now: wed), isTrue);
      expect(progressStripVisible(const WeeklyProgress(0, 2, false), hiddenWeek: null, now: wed), isTrue); // e.g. the Connect task
    });
    test('hidden while loading', () {
      expect(progressStripVisible(const WeeklyProgress(2, 4, true), hiddenWeek: null, now: wed), isFalse);
    });
    test('hidden when all tasks are done', () {
      expect(progressStripVisible(const WeeklyProgress(4, 4, false), hiddenWeek: null, now: wed), isFalse);
    });
    test('hidden when dismissed this week, back next week', () {
      const p = WeeklyProgress(3, 4, false);
      expect(progressStripVisible(p, hiddenWeek: '2026-11-23', now: wed), isFalse);
      expect(progressStripVisible(p, hiddenWeek: '2026-11-16', now: wed), isTrue);
      expect(progressStripVisible(p, hiddenWeek: '2026-11-23', now: DateTime(2026, 11, 30)), isTrue);
    });
  });

  group('saved dismissal', () {
    test('is stored under the agreed key and read back', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await loadProgressStripHiddenWeek(), isNull);
      await saveProgressStripHiddenWeek('2026-11-23');
      expect(await loadProgressStripHiddenWeek(), '2026-11-23');
      expect((await SharedPreferences.getInstance()).getString('progress_strip_hidden_week'), '2026-11-23');
    });
  });

  group('ProgressStrip widget', () {
    Widget host({required WeeklyProgress p, VoidCallback? onOpen, VoidCallback? onClose}) => ProviderScope(
          child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(alignment: Alignment.bottomCenter, child: ProgressStrip(progress: p, onOpen: onOpen ?? () {}, onClose: onClose ?? () {})),
            ),
          ),
        ));

    testWidgets('shows the real numbers, the link and a thin 4 dp bar; no overflow at 360x800', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(p: const WeeklyProgress(3, 4, false)));
      expect(find.text('3 of 4 done this week'), findsOneWidget);
      expect(find.text("See what's left"), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(bar.minHeight, 4);
      expect(bar.value, closeTo(0.75, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping the strip opens the to-do; the X closes without opening', (tester) async {
      var opened = 0, closed = 0;
      await tester.pumpWidget(host(p: const WeeklyProgress(1, 4, false), onOpen: () => opened++, onClose: () => closed++));
      await tester.tap(find.text('1 of 4 done this week'));
      expect(opened, 1);
      await tester.tap(find.text("See what's left"));
      expect(opened, 2);
      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(closed, 1);
      expect(opened, 2);
    });
  });

  group('strip reads the same tasks as the card and opens the to-do sheet', () {
    Widget app({required bool verified, List<ReviewRequest> requests = const [], List<ActivityEntry> activity = const []}) {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) => Scaffold(
              body: Consumer(builder: (context, ref, _) {
                final p = weeklyProgress(weeklyTasksFor(ref, verified: verified));
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: ProgressStrip(progress: p, onOpen: () => showWeeklyTodoSheet(context, verified: verified, unread: 0), onClose: () {}),
                );
              }),
            ),
          ),
          GoRoute(path: '/photos', builder: (_, _) => const Scaffold(body: Text('went to photos'))),
        ],
      );
      return ProviderScope(
        overrides: [
          googleReviewsProvider.overrideWith((ref) async => const GoogleReviewsPage(reviews: [])),
          activityProvider.overrideWith((ref) async => activity),
          reviewRequestsProvider.overrideWith((ref) async => requests),
        ],
        child: MaterialApp.router(routerConfig: router),
      );
    }

    testWidgets('text follows the new four tasks', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(verified: true));
      await tester.pumpAndSettle();
      // No reviews waiting = reply done; the other three are open.
      expect(find.text('1 of 4 done this week'), findsOneWidget);
    });

    testWidgets('text follows a changed target', (tester) async {
      SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":3,"ask":1,"photo":1,"post":1}'});
      final r = ReviewRequest(id: 'x', phone: '919800000000', country: 'IN', createdAt: DateTime.now());
      await tester.pumpWidget(app(verified: true, requests: [r]));
      await tester.pumpAndSettle();
      expect(find.text('2 of 4 done this week'), findsOneWidget); // ask met by the lower target
    });

    testWidgets('unlinked: total is the real number of tasks', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(verified: false));
      await tester.pumpAndSettle();
      expect(find.text('0 of 2 done this week'), findsOneWidget);
    });

    testWidgets("tapping the strip or See what's left opens the sheet with the same rows", (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(app(verified: true));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 of 4 done this week'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly to-do'), findsOneWidget);
      expect(find.text('1 of 4 done'), findsOneWidget);
      expect(find.text('Ask customers for reviews'), findsOneWidget);
      expect(find.text('Targets'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10)); // the barrier closes the sheet
      await tester.pumpAndSettle();
      expect(find.text('Weekly to-do'), findsNothing);
      await tester.tap(find.text("See what's left"));
      await tester.pumpAndSettle();
      expect(find.text('Weekly to-do'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.text('went to photos'), findsOneWidget);
    });
  });
}
