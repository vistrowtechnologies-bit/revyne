import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/home/weekly_idea_card.dart';

class FakeRepo implements WeeklyIdeaRepository {
  FakeRepo({this.current_, this.next, this.limit, this.currentError});

  Suggestion? current_;
  Suggestion? next;
  String? limit;
  Object? currentError;
  final calls = <String>[];

  @override
  Future<Suggestion?> current() async {
    calls.add('current');
    if (currentError != null) throw currentError!;
    return current_;
  }

  @override
  Future<({Suggestion? suggestion, String? limit})> another(String id) async {
    calls.add('another:$id');
    if (limit != null) return (suggestion: null, limit: limit);
    current_ = next;
    return (suggestion: next, limit: null);
  }

  @override
  Future<void> dismiss(String id) async {
    calls.add('dismiss:$id');
    current_ = null;
  }

  @override
  Future<void> markUsed(String id) async => calls.add('used:$id');
}

const evergreen = Suggestion(id: 'a', topic: 'Show your best seller', summary: 'Share a photo of your most loved item.', kind: 'evergreen');
const festive = Suggestion(id: 'b', topic: 'Diwali offer', summary: 'Announce a festive offer.', kind: 'festival', festival: 'Diwali', imageHint: 'Lamps on the counter');

Widget host(FakeRepo repo) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [GoRoute(path: '/home', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: WeeklyIdeaCard())))],
  );
  return ProviderScope(
    overrides: [
      weeklyIdeaRepositoryProvider.overrideWithValue(repo),
      weeklyIdeaProvider.overrideWith((ref) => ref.watch(weeklyIdeaRepositoryProvider).current()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  group('Suggestion', () {
    test('fromJson reads every field and tolerates missing ones', () {
      final s = Suggestion.fromJson({'id': 'x', 'weekStart': '2026-11-23', 'topic': 'T', 'kind': 'festival', 'festival': 'Holi', 'summary': 'S', 'imageHint': 'H', 'status': 'new'});
      expect(s.festivalLabel, 'Festival · Holi');
      expect(s.imageHint, 'H');
      final bare = Suggestion.fromJson({'id': 'y'});
      expect(bare.topic, '');
      expect(bare.kind, 'evergreen');
      expect(bare.isFestival, isFalse);
      expect(bare.status, 'new');
      expect(Suggestion.fromJson({'id': 'z', 'kind': 'festival'}).festivalLabel, 'Festival');
    });

    test('only a new idea is shown', () {
      expect(Suggestion.shownOnly(null), isNull);
      expect(Suggestion.shownOnly(Suggestion.fromJson({'id': 'a', 'status': 'dismissed'})), isNull);
      expect(Suggestion.shownOnly(Suggestion.fromJson({'id': 'a', 'status': 'used'})), isNull);
      expect(Suggestion.shownOnly(evergreen), evergreen);
    });
  });

  group('WeeklyIdeaCard', () {
    testWidgets('loading shows a skeleton', (tester) async {
      final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const Scaffold(body: WeeklyIdeaCard()))]);
      await tester.pumpWidget(ProviderScope(
        overrides: [weeklyIdeaProvider.overrideWith((ref) => Completer<Suggestion?>().future)],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pump();
      expect(find.text("THIS WEEK'S IDEA"), findsOneWidget);
      expect(find.bySemanticsLabel("Loading this week's idea"), findsOneWidget);
      expect(find.text('Review & post'), findsNothing);
    });

    testWidgets('error shows the message and Retry reloads', (tester) async {
      final repo = FakeRepo(currentError: const WeeklyIdeaException('Boom'));
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      expect(find.text("This week's idea isn't ready"), findsOneWidget);
      expect(find.text('Boom'), findsOneWidget);
      repo.currentError = null;
      repo.current_ = evergreen;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Show your best seller'), findsOneWidget);
    });

    testWidgets('no idea shows nothing', (tester) async {
      await tester.pumpWidget(host(FakeRepo()));
      await tester.pumpAndSettle();
      expect(find.text("THIS WEEK'S IDEA"), findsNothing);
    });

    testWidgets('evergreen idea: no festival pill, no photo row, has the draft note and Review & post', (tester) async {
      await tester.pumpWidget(host(FakeRepo(current_: evergreen)));
      await tester.pumpAndSettle();
      expect(find.text('Show your best seller'), findsOneWidget);
      expect(find.textContaining('Festival'), findsNothing);
      expect(find.textContaining('Photo idea'), findsNothing);
      expect(find.text(weeklyIdeaDraftNote), findsOneWidget);
      expect(find.text('Review & post'), findsOneWidget);
      expect(find.byIcon(Icons.edit), findsOneWidget);
      expect(find.widgetWithText(CardActionButton, 'Review & post'), findsOneWidget);
      expect(find.text('Another idea'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
    });

    testWidgets('festival idea shows the pill and the photo idea', (tester) async {
      await tester.pumpWidget(host(FakeRepo(current_: festive)));
      await tester.pumpAndSettle();
      expect(find.text('Festival · Diwali'), findsOneWidget);
      expect(find.text('Photo idea: Lamps on the counter'), findsOneWidget);
    });

    testWidgets('Another idea swaps in the new idea', (tester) async {
      final repo = FakeRepo(current_: evergreen, next: festive);
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Another idea'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('another:a'));
      expect(find.text('Diwali offer'), findsOneWidget);
      expect(find.text('Show your best seller'), findsNothing);
    });

    testWidgets('Another idea at the limit shows the message and keeps the idea', (tester) async {
      final repo = FakeRepo(current_: evergreen, limit: 'No more ideas this week.');
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Another idea'));
      await tester.pumpAndSettle();
      expect(find.text('No more ideas this week.'), findsOneWidget);
      expect(find.text('Show your best seller'), findsOneWidget);
    });

    testWidgets('Not now hides the card and tells the server', (tester) async {
      final repo = FakeRepo(current_: evergreen);
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('dismiss:a'));
      expect(find.text("THIS WEEK'S IDEA"), findsNothing);
      expect(find.text('Show your best seller'), findsNothing);
    });

    for (final scale in [1.0, 1.3]) {
      testWidgets('Another idea stays on one line at 360 dp, text scale $scale', (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MediaQuery(
          data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
          child: host(FakeRepo(current_: evergreen)),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final label = tester.getSize(find.text('Another idea'));
        final fontSize = tester.widget<Text>(find.text('Another idea')).style?.fontSize ?? 14;
        // One line: height stays under two lines of the (scaled) font.
        expect(label.height, lessThan(fontSize * scale * 2));
        final button = tester.getRect(find.ancestor(of: find.text('Another idea'), matching: find.byType(OutlinedButton)).first);
        expect(tester.getRect(find.text('Another idea')).right, lessThanOrEqualTo(button.right));
      });
    }
  });
}
