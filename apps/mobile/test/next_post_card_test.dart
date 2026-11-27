import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/next_post_card.dart';

final now = DateTime(2026, 11, 27, 12);

ScheduledPost post(
  String id,
  String status, {
  int inDays = 1,
  String? title,
  String summary = 'Diwali offer on all sweets',
  PostType type = PostType.update,
}) => ScheduledPost(
  id: id,
  type: type,
  summary: summary,
  title: title,
  publishAt: now.add(Duration(days: inDays)),
  status: status,
);

Widget host({Future<List<ScheduledPost>> Function()? load}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => Scaffold(
          body: ListView(children: [NextPostCard(now: now)]),
        ),
      ),
      GoRoute(
        path: '/google',
        builder: (_, _) => const Scaffold(body: Text('went to google')),
      ),
    ],
  );
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      scheduledPostsProvider.overrideWith(
        (ref) => (load ?? () async => <ScheduledPost>[])(),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  test('next post: earliest pending or publishing wins; others ignored', () {
    final n = nextScheduledPost([
      post('later', 'pending', inDays: 5),
      post('cancelled', 'cancelled', inDays: 0),
      post('published', 'published', inDays: 0),
      post('failed', 'failed', inDays: -1),
      post('soon', 'publishing', inDays: 2),
      post('soonest', 'pending', inDays: 1),
    ]);
    expect(n!.id, 'soonest');
    expect(
      nextScheduledPost([
        post('a', 'cancelled'),
        post('b', 'published'),
        post('c', 'failed'),
      ]),
      isNull,
    );
    expect(nextScheduledPost(const []), isNull);
  });

  test('failed in the last 7 days: 0, 1, many; older ones not counted', () {
    expect(failedInLastWeek(const [], now), 0);
    expect(failedInLastWeek([post('a', 'failed', inDays: -2)], now), 1);
    expect(
      failedInLastWeek([
        post('a', 'failed', inDays: -2),
        post('b', 'failed', inDays: -6),
        post('c', 'pending'),
      ], now),
      2,
    );
    expect(failedInLastWeek([post('a', 'failed', inDays: -9)], now), 0);
    expect(
      failedPostsLine(1),
      "1 post couldn't be published in the last 7 days",
    );
    expect(
      failedPostsLine(3),
      "3 posts couldn't be published in the last 7 days",
    );
  });

  testWidgets(
    'shows the next post with status, type, date, title, clamped text and the approval note',
    (tester) async {
      await tester.pumpWidget(
        host(
          load: () async => [
            post('b', 'pending', inDays: 3, title: 'Later'),
            post(
              'a',
              'pending',
              inDays: 1,
              title: 'Festival offer',
              type: PostType.offer,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('NEXT POST'), findsOneWidget);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(
        find.textContaining('Offer · Scheduled for Sat 28 Nov, 12:00 pm'),
        findsOneWidget,
      );
      expect(find.text('Festival offer'), findsOneWidget);
      expect(find.text('Later'), findsNothing);
      expect(
        tester.widget<Text>(find.text('Diwali offer on all sweets')).maxLines,
        2,
      );
      expect(
        find.text(
          'You approved this post when you scheduled it. Cancel it any time before it goes out.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('countdown'), findsNothing);
      expect(find.textContaining('auto'), findsNothing);
      expect(find.text('Nothing scheduled'), findsNothing);
    },
  );

  testWidgets(
    'a publishing post reads "Posting now"; no title means no title line',
    (tester) async {
      await tester.pumpWidget(
        host(load: () async => [post('a', 'publishing')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Posting now'), findsOneWidget);
      expect(find.text('Diwali offer on all sweets'), findsOneWidget);
    },
  );

  testWidgets(
    'nothing scheduled: message and a Create button, no failed line',
    (tester) async {
      await tester.pumpWidget(
        host(
          load: () async => [post('x', 'cancelled'), post('y', 'published')],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing scheduled'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Create'), findsOneWidget);
      expect(find.textContaining("couldn't be published"), findsNothing);
      expect(find.textContaining('You approved'), findsNothing);
    },
  );

  testWidgets('failed line: singular, plural, and it goes to the Google tab', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(load: () async => [post('f', 'failed', inDays: -1)]),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("1 post couldn't be published in the last 7 days"),
      findsOneWidget,
    );
    await tester.tap(find.textContaining("couldn't be published"));
    await tester.pumpAndSettle();
    expect(find.text('went to google'), findsOneWidget);

    await tester.pumpWidget(
      host(
        load: () async => [
          post('f', 'failed', inDays: -1),
          post('g', 'failed', inDays: -3),
          post('p', 'pending'),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text("2 posts couldn't be published in the last 7 days"),
      findsOneWidget,
    );
    expect(find.text('Scheduled'), findsOneWidget);
  });

  testWidgets(
    'loading says checking (no "Nothing scheduled"); error says couldn\'t load',
    (tester) async {
      await tester.pumpWidget(
        host(
          load: () => Future<List<ScheduledPost>>.delayed(
            const Duration(seconds: 5),
            () => [],
          ),
        ),
      );
      await tester.pump();
      expect(
        find.bySemanticsLabel('Checking scheduled posts…'),
        findsOneWidget,
      );
      expect(find.text('Nothing scheduled'), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 6));

      await tester.pumpWidget(
        host(load: () => Future<List<ScheduledPost>>.error(Exception('x'))),
      );
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load your scheduled posts."), findsOneWidget);
      expect(find.text('Nothing scheduled'), findsNothing);
    },
  );

  testWidgets('All posts goes to the Google tab', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.tap(find.text('All posts'));
    await tester.pumpAndSettle();
    expect(find.text('went to google'), findsOneWidget);
  });
}
