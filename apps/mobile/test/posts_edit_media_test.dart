import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';
import 'package:revyne_app/features/posts/post_filters.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

class _Repo extends ContentRepository {
  _Repo() : super(_client);
  final calls = <String?>[];
  final cancelled = <String>[];
  @override
  Future<void> schedulePost(PostForm form, DateTime publishAt, {String? mediaPath}) async => calls.add(mediaPath);
  @override
  Future<void> cancelScheduled(String id) async => cancelled.add(id);
}

void main() {
  test('PostItem carries the scheduled post media path', () {
    final p = ScheduledPost(id: 's', type: PostType.update, summary: 'x', publishAt: DateTime(2030), status: 'pending', mediaPath: 'b/poster.png');
    expect(PostItem.fromScheduled(p).mediaPath, 'b/poster.png');
  });

  testWidgets('editing a scheduled post keeps its image in the new schedule call', (t) async {
    final repo = _Repo();
    final item = PostItem.fromScheduled(ScheduledPost(
      id: 's1',
      type: PostType.update,
      summary: 'Diwali sale',
      publishAt: DateTime.now().add(const Duration(days: 3)),
      status: 'pending',
      mediaPath: 'biz/poster.png',
    ));
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [supabaseProvider.overrideWithValue(_client), contentRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(home: PostDetailScreen(item: item)),
    ));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('post-bar-button')));
    await t.pumpAndSettle();
    expect(find.text('Save your changes?'), findsOneWidget); // confirm still comes first
    expect(repo.calls, isEmpty);
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(repo.calls, ['biz/poster.png']);
    expect(repo.cancelled, ['s1']);
  });
}
