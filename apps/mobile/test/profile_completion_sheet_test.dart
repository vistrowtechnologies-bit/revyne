import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/home/profile_completion_card.dart';

const _profile = GbpProfile(title: 'Shop', description: '', phone: '', website: '', hours: [], specialHours: []);

ScoreItem _i(String key, int earned, int max) => ScoreItem(key: key, label: key, earned: earned, max: max);

ProfileView view({bool description = true, bool hours = true, bool phone = true, bool website = true, int photoPts = 6, int postPts = 3}) =>
    ProfileView(profile: _profile, score: 50, items: [
      _i('description', description ? 10 : 0, 10),
      _i('photos', photoPts, 10),
      _i('hours', hours ? 8 : 0, 8),
      _i('posts', postPts, 6),
      _i('phone', phone ? 6 : 0, 6),
      _i('website', website ? 6 : 0, 6),
    ]);

ProfileView Function() current = view;

Widget host() {
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: ProfileCompletionCard()))),
    for (final p in ['/home/google', '/photos', '/posts']) GoRoute(path: p, builder: (_, s) => Scaffold(body: Text('went to ${s.uri}'))),
  ]);
  return ProviderScope(overrides: [gbpProfileProvider.overrideWith((ref) async => current())], child: MaterialApp.router(routerConfig: router));
}

void phone(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w * 3, h * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Color segColor(WidgetTester tester, String key) {
  // The painted value (animated), not the target set on the AnimatedContainer.
  final box = tester.widget<DecoratedBox>(find.descendant(of: find.byKey(ValueKey('completion-segment-$key')), matching: find.byType(DecoratedBox)));
  return (box.decoration as BoxDecoration).color!;
}

void main() {
  setUp(() {
    CompletionSession.reset();
    current = view;
  });

  const order = ['description', 'hours', 'photos', 'phone', 'website', 'posts'];

  testWidgets('tapping the card opens the sheet with six steps, ticks for done, buttons for open', (tester) async {
    current = () => view(hours: false, website: false);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(find.text('4 of 6 steps')) + const Offset(0, -4));
    await tester.pumpAndSettle();
    expect(find.text('Complete your profile'), findsWidgets);
    expect(find.text('4 of 6 steps done'), findsOneWidget);
    for (final k in order) {
      expect(find.byKey(ValueKey('completion-step-$k')), findsOneWidget);
    }
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(2));
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.byType(CardActionButton)), findsNWidgets(2));
    expect(find.descendant(of: find.byKey(const ValueKey('completion-step-hours')), matching: find.byType(CardActionButton)), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('completion-step-description')), matching: find.byType(CardActionButton)), findsNothing);
    expect(find.text('Add opening hours'), findsWidgets);
    expect(find.text('Add your website'), findsOneWidget);
  });

  for (final (key, route) in [('hours', '/home/google'), ('photos', '/photos'), ('posts', '/posts'), ('website', '/home/google')]) {
    testWidgets('sheet button for $key closes the sheet and opens $route', (tester) async {
      current = () => view(
            hours: key != 'hours',
            photoPts: key == 'photos' ? 3 : 6,
            postPts: key == 'posts' ? 0 : 3,
            website: key != 'website',
          );
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(find.text('5 of 6 steps')) + const Offset(0, -4));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byKey(ValueKey('completion-step-$key')), matching: find.byType(CardActionButton)));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('went to $route'), findsOneWidget);
    });
  }

  testWidgets('segment turns green with a 150 ms animation when a step flips to done', (tester) async {
    current = () => view(phone: false);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(segColor(tester, 'phone'), isNot(const Color(0xFF0B7F57)));
    current = () => view(phone: true, website: false);
    ProviderScope.containerOf(tester.element(find.byType(ProfileCompletionCard))).invalidate(gbpProfileProvider);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 75));
    final mid = segColor(tester, 'phone');
    expect(mid, isNot(const Color(0xFF0B7F57)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(segColor(tester, 'phone'), const Color(0xFF0B7F57));
    expect(find.text('Next: Add your website'), findsOneWidget);
  });

  testWidgets('complete tile shows once after the count rises to 6, then is gone', (tester) async {
    current = () => view(phone: false);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    current = view;
    ProviderScope.containerOf(tester.element(find.byType(ProfileCompletionCard))).invalidate(gbpProfileProvider);
    await tester.pumpAndSettle();
    expect(find.text('Profile complete — nice work'), findsOneWidget);
    expect(find.textContaining('Next:'), findsNothing);
    // A fresh card (new session of the screen) at 6 of 6 stays hidden.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.text('Profile complete — nice work'), findsNothing);
    expect(find.text('COMPLETE YOUR PROFILE'), findsNothing);
  });

  testWidgets('already complete at start shows nothing', (tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.text('Profile complete — nice work'), findsNothing);
    expect(find.text('COMPLETE YOUR PROFILE'), findsNothing);
  });

  for (final (w, h) in [(360.0, 800.0), (360.0, 640.0)]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no overflow at ${w.toInt()}x${h.toInt()} text scale $scale', (tester) async {
        phone(tester, w, h);
        current = () => view(description: false, hours: false, photoPts: 0, phone: false, website: false, postPts: 0);
        final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: ProfileCompletionCard())))]);
        await tester.pumpWidget(ProviderScope(
          overrides: [gbpProfileProvider.overrideWith((ref) async => current())],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tapAt(tester.getTopLeft(find.text('0 of 6 steps')) + const Offset(0, -4));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
