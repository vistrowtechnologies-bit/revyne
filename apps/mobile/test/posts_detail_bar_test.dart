import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';
import 'package:revyne_app/features/posts/post_filters.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

Future<void> _open(WidgetTester t, PostItem item) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [supabaseProvider.overrideWithValue(_client)],
    child: MaterialApp(home: PostDetailScreen(item: item)),
  ));
  await t.pumpAndSettle();
}

final _bar = find.byKey(const ValueKey('post-bar-button'));
final _barStatus = find.byKey(const ValueKey('post-bar-status'));

void main() {
  final sched = PostItem.fromScheduled(ScheduledPost(id: 's1', type: PostType.update, summary: 'Diwali sale', publishAt: DateTime.now().add(const Duration(days: 3)), status: 'pending'));
  final failed = PostItem.fromScheduled(ScheduledPost(id: 'f1', type: PostType.update, summary: 'Oops', publishAt: DateTime.now().subtract(const Duration(days: 1)), status: 'failed'));
  final idea = PostItem.fromIdea(Suggestion(id: 'i', topic: 'Festival offer', summary: 'Tell people', status: 'new'));
  final live = PostItem.fromGbp(GbpPost(name: 'p1', type: PostType.update, summary: 'Live', state: 'LIVE', createdAt: DateTime.now()));
  final rejected = PostItem.fromGbp(GbpPost(name: 'p2', type: PostType.update, summary: 'Nope', state: 'REJECTED', createdAt: DateTime.now()));

  testWidgets('scheduled: Save changes in the bar with status, opens the confirm dialog', (t) async {
    await _open(t, sched);
    expect(t.takeException(), isNull);
    expect(find.descendant(of: _bar, matching: find.text('Save changes')), findsOneWidget);
    expect(tester(t, _barStatus), startsWith('Scheduled for'));
    expect(find.text('Cancel this post'), findsOneWidget);
    expect(t.getSize(find.descendant(of: _bar, matching: find.byType(InkWell))).height, 48);
    await t.tap(_bar);
    await t.pumpAndSettle();
    expect(find.text('Save your changes?'), findsOneWidget);
  });

  testWidgets('failed: Retry in the bar, red Failed status, Save changes stays in the body', (t) async {
    await _open(t, failed);
    expect(t.takeException(), isNull);
    expect(find.descendant(of: _bar, matching: find.text('Retry')), findsOneWidget);
    expect(tester(t, _barStatus), 'Failed');
    expect(find.text('Save changes'), findsOneWidget);
    await t.tap(_bar);
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('idea: Review & post in the bar, Not this one in the body', (t) async {
    await _open(t, idea);
    expect(t.takeException(), isNull);
    expect(find.descendant(of: _bar, matching: find.text('Review & post')), findsOneWidget);
    expect(tester(t, _barStatus), 'Waiting for you to review');
    expect(find.text('Not this one'), findsOneWidget);
  });

  testWidgets('live and rejected posts have no bar', (t) async {
    for (final it in [live, rejected]) {
      await _open(t, it);
      expect(t.takeException(), isNull);
      expect(_bar, findsNothing);
      expect(find.text('Delete post'), findsOneWidget);
    }
  });

  testWidgets('the body keeps extra bottom padding when the bar is showing', (t) async {
    await _open(t, sched);
    final list = t.widget<ListView>(find.byType(ListView));
    expect((list.padding as EdgeInsets).bottom, greaterThan(16));
  });
}

String tester(WidgetTester t, Finder f) => t.widget<Text>(f).data!;
