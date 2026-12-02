import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/activity/activity_screen.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/home/weekly_card.dart';
import 'package:revyne_app/features/home/weekly_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host({bool verified = true, int unread = 0}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, _) => Scaffold(
          body: ListView(children: [
            Builder(builder: (c) => TextButton(onPressed: () => showWeeklyTodoSheet(c, verified: verified, unread: unread), child: const Text('open sheet'))),
            WeeklyTodoCard(unread: unread, verified: verified),
          ]),
        ),
      ),
      for (final p in ['/reviews', '/get-reviews', '/home/google', '/photos', '/posts'])
        GoRoute(path: p, builder: (_, state) => Scaffold(body: Text('went to ${state.uri}'))),
    ],
  );
  return ProviderScope(
    overrides: [
      googleReviewsProvider.overrideWith((ref) async => GoogleReviewsPage(reviews: [GoogleReview(id: 'a', rating: 5, comment: 'x', createdAt: DateTime(2026, 11, 20))])),
      activityProvider.overrideWith((ref) async => <ActivityEntry>[]),
      reviewRequestsProvider.overrideWith((ref) async => <ReviewRequest>[]),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

IconButton stepper(WidgetTester tester, String tooltip) =>
    tester.widget(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == tooltip));

Future<void> openTargets(WidgetTester tester) async {
  await tester.tap(find.text('Targets'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Targets sheet: four steppers with the defaults, 40 dp round buttons, 48 dp Save', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await openTargets(tester);
    expect(find.text('Weekly targets'), findsOneWidget);
    for (final l in ['Replies to reviews', 'Review requests', 'Photos', 'Posts approved']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(find.text('Cancel'), findsOneWidget);
    // Defaults 3 / 5 / 1 / 1 (the card behind shows other numbers, so look inside the sheet).
    final sheet = find.byType(WeeklyTargetsSheet);
    for (final n in ['3', '5']) {
      expect(find.descendant(of: sheet, matching: find.text(n)), findsOneWidget);
    }
    expect(find.descendant(of: sheet, matching: find.text('1')), findsNWidgets(2));
    expect(tester.getSize(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More photos')), const Size(40, 40));
    expect(tester.getSize(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'Fewer photos')), const Size(40, 40));
    expect(tester.getSize(find.widgetWithText(InkWell, 'Save')).height, 48);
  });

  testWidgets('minus is disabled at 1, plus is disabled at 50', (tester) async {
    SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":50,"ask":2,"photo":1,"post":1}'});
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await openTargets(tester);
    expect(stepper(tester, 'Fewer photos').onPressed, isNull);
    expect(stepper(tester, 'More photos').onPressed, isNotNull);
    expect(stepper(tester, 'More replies to reviews').onPressed, isNull);
    expect(stepper(tester, 'Fewer replies to reviews').onPressed, isNotNull);
    // Walk "Review requests" 2 -> 1: minus then becomes disabled.
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'Fewer review requests'));
    await tester.pump();
    expect(stepper(tester, 'Fewer review requests').onPressed, isNull);
    // And 1 -> 2 enables it again.
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More review requests'));
    await tester.pump();
    expect(stepper(tester, 'Fewer review requests').onPressed, isNotNull);
  });

  testWidgets('Save stores the numbers and updates the card at once; Cancel does not', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.text('0 of 5 requests sent in 7 days'), findsOneWidget);

    await openTargets(tester);
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More review requests'));
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More photos'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 5 requests sent in 7 days'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('weekly_targets'), isNull);

    await openTargets(tester);
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More review requests'));
    await tester.tap(find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'More photos'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly targets'), findsNothing);
    expect(find.text('0 of 6 requests sent in 7 days'), findsOneWidget);
    expect(find.text('0 of 2 photos added in 7 days'), findsOneWidget);
    final raw = (await SharedPreferences.getInstance()).getString('weekly_targets');
    expect(raw, '{"reply":3,"ask":6,"photo":2,"post":1}');
  });

  testWidgets('Reset puts the steppers back to 3/5/1/1 before Save, then Save stores the defaults', (tester) async {
    SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":7,"ask":9,"photo":4,"post":6}'});
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await openTargets(tester);
    expect(find.text('9'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pump();
    final sheet = find.byType(WeeklyTargetsSheet);
    for (final n in ['3', '5']) {
      expect(find.descendant(of: sheet, matching: find.text(n)), findsOneWidget);
    }
    expect(find.descendant(of: sheet, matching: find.text('1')), findsNWidgets(2));
    // Nothing is stored until Save.
    expect((await SharedPreferences.getInstance()).getString('weekly_targets'), contains('"reply":7'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getString('weekly_targets'), '{"reply":3,"ask":5,"photo":1,"post":1}');
  });

  testWidgets('saved targets are used next time (read from storage)', (tester) async {
    SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":3,"ask":9,"photo":1,"post":1}'});
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.text('0 of 9 requests sent in 7 days'), findsOneWidget);
  });

  testWidgets('to-do sheet: same rows and Targets button; its buttons close it and navigate', (tester) async {
    await tester.pumpWidget(host(unread: 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly to-do'), findsOneWidget);
    final sheet = find.byType(WeeklyTodoBody).last;
    expect(find.descendant(of: sheet, matching: find.text('Reply to reviews')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text("Approve this week's post")), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('Targets')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.text('2 unread private messages')), findsOneWidget);
    expect(find.descendant(of: sheet, matching: find.byType(CardActionButton)), findsOneWidget);

    // Targets from inside the sheet works too.
    await tester.tap(find.descendant(of: sheet, matching: find.text('Targets')));
    await tester.pumpAndSettle();
    expect(find.text('Weekly targets'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(of: sheet, matching: find.widgetWithText(TextButton, 'Add')));
    await tester.pumpAndSettle();
    expect(find.text('went to /photos'), findsOneWidget);
    expect(find.text('Weekly to-do'), findsNothing);
  });

  for (final size in [const Size(360, 800), const Size(360, 640)]) {
    testWidgets('to-do sheet has no overflow at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      tester.view.physicalSize = Size(size.width * 3, size.height * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(unread: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly to-do'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
