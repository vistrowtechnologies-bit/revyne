import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/home/profile_completion.dart';
import 'package:revyne_app/features/home/profile_completion_card.dart';

const _profile = GbpProfile(title: 'Shop', description: '', phone: '', website: '', hours: [], specialHours: []);

ScoreItem _i(String key, int earned, int max) => ScoreItem(key: key, label: key, earned: earned, max: max);

ProfileView view({bool description = true, bool hours = true, bool phone = true, bool website = true, int photoPts = 6, int postPts = 3, bool dropPosts = false}) =>
    ProfileView(profile: _profile, score: 50, items: [
      _i('rating', 0, 20),
      _i('description', description ? 10 : 0, 10),
      _i('photos', photoPts, 10),
      _i('hours', hours ? 8 : 0, 8),
      if (!dropPosts) _i('posts', postPts, 6),
      _i('phone', phone ? 6 : 0, 6),
      _i('website', website ? 6 : 0, 6),
    ]);

void main() {
  setUp(CompletionSession.reset);

  test('all six done', () {
    final c = profileCompletion(view())!;
    expect(c.total, 6);
    expect(c.doneCount, 6);
    expect(c.complete, isTrue);
    expect(c.next, isNull);
  });

  test('counts and picks the first missing step with its route', () {
    final c = profileCompletion(view(description: false, photoPts: 3, postPts: 0))!;
    expect(c.doneCount, 3);
    expect(c.next!.key, 'description');
    expect(c.next!.route, '/home/google');
    final d = profileCompletion(view(photoPts: 3))!;
    expect(d.next!.key, 'photos');
    expect(d.next!.route, '/photos');
    final e = profileCompletion(view(postPts: 0))!;
    expect(e.next!.key, 'posts');
    expect(e.next!.route, '/posts');
  });

  test('photos need 3 and posts need one in 30 days', () {
    expect(profileCompletion(view(photoPts: 6))!.steps.firstWhere((s) => s.key == 'photos').done, isTrue);
    expect(profileCompletion(view(postPts: 3))!.steps.firstWhere((s) => s.key == 'posts').done, isTrue);
    expect(profileCompletion(view(postPts: 0))!.steps.firstWhere((s) => s.key == 'posts').done, isFalse);
  });

  test('no data or a missing item gives nothing, never 0 of 6', () {
    expect(profileCompletion(null), isNull);
    expect(profileCompletion(view(dropPosts: true)), isNull);
  });

  Widget host(Future<ProfileView> Function() load) {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: ProfileCompletionCard()))),
      for (final p in ['/home/google', '/photos', '/posts']) GoRoute(path: p, builder: (_, s) => Scaffold(body: Text('went to ${s.uri}'))),
    ]);
    return ProviderScope(overrides: [gbpProfileProvider.overrideWith((ref) => load())], child: MaterialApp.router(routerConfig: router));
  }

  testWidgets('card shows count, next step and opens the right page', (tester) async {
    await tester.pumpWidget(host(() async => view(hours: false, photoPts: 3)));
    await tester.pumpAndSettle();
    expect(find.text('COMPLETE YOUR PROFILE'), findsOneWidget);
    expect(find.text('4 of 6 steps'), findsOneWidget);
    expect(find.text('Next: Add opening hours'), findsOneWidget);
    await tester.tap(find.text('Do it'));
    await tester.pumpAndSettle();
    expect(find.text('went to /home/google'), findsOneWidget);
  });

  testWidgets('hidden at 6 of 6 and on error', (tester) async {
    await tester.pumpWidget(host(() async => view()));
    await tester.pumpAndSettle();
    expect(find.text('COMPLETE YOUR PROFILE'), findsNothing);
    await tester.pumpWidget(host(() async => throw const ProfileException('nope')));
    await tester.pumpAndSettle();
    expect(find.text('COMPLETE YOUR PROFILE'), findsNothing);
  });

  testWidgets('loading shows a skeleton, not 0 of 6', (tester) async {
    await tester.pumpWidget(host(() => Future<ProfileView>.delayed(const Duration(seconds: 5), view)));
    await tester.pump();
    expect(find.text('COMPLETE YOUR PROFILE'), findsOneWidget);
    expect(find.textContaining('of 6'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });
}
