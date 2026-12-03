import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/posts/post_data.dart';
import 'package:revyne_app/features/posts/posts_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final testClient = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

/// Until armed a provider answers at once; after that each build waits on a completer the test controls.
class _Gate<T> {
  _Gate(this.first);
  final T first;
  int builds = 0;
  bool armed = false; // once set, every load waits for the test
  final pending = <Completer<T>>[];
  Future<T> load() {
    builds++;
    if (!armed) return Future.value(first);
    final c = Completer<T>();
    pending.add(c);
    return c.future;
  }
}

Future<void> spin(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late _Gate<List<GbpPost>> posts;
  late _Gate<List<ScheduledPost>> scheduled;
  late _Gate<Suggestion?> weekly;
  late _Gate<List<Suggestion>> ideas;

  Future<void> pump(WidgetTester t) async {
    posts = _Gate(<GbpPost>[]);
    scheduled = _Gate(<ScheduledPost>[]);
    weekly = _Gate<Suggestion?>(null);
    ideas = _Gate(<Suggestion>[]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        supabaseProvider.overrideWithValue(testClient),
        notificationsProvider.overrideWith((ref) async => <AppNotification>[]),
        myPhotoUrlProvider.overrideWith((ref) async => null),
        gbpPostsProvider.overrideWith((ref) => posts.load()),
        scheduledPostsProvider.overrideWith((ref) => scheduled.load()),
        weeklyIdeaProvider.overrideWith((ref) => weekly.load()),
        postIdeasProvider.overrideWith((ref) => ideas.load()),
      ],
      child: const MaterialApp(home: PostsScreen()),
    ));
    await t.pumpAndSettle();
    for (final g in <_Gate<Object?>>[posts, scheduled, weekly, ideas]) {
      g.armed = true;
      g.builds = 0;
    }
  }

  testWidgets('refresh waits for all four providers to reload', (t) async {
    await pump(t);
    var done = false;
    final refresh = t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show().then((_) => done = true);
    await spin(t);
    // The four lists were invalidated and are reloading; the spinner is still up.
    for (final g in [posts.builds, scheduled.builds, weekly.builds, ideas.builds]) {
      expect(g, 1);
    }
    posts.pending.single.complete(<GbpPost>[]);
    scheduled.pending.single.complete(<ScheduledPost>[]);
    weekly.pending.single.complete(null);
    await t.pump(const Duration(milliseconds: 50));
    expect(done, isFalse, reason: 'one list is still loading');
    ideas.pending.single.complete(<Suggestion>[]);
    await t.pump(const Duration(milliseconds: 50));
    await refresh;
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('refresh swallows load errors and still finishes', (t) async {
    await pump(t);
    var done = false;
    final refresh = t.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show().then((_) => done = true);
    await spin(t);
    posts.pending.single.completeError(Exception('posts down'));
    scheduled.pending.single.completeError(Exception('scheduled down'));
    weekly.pending.single.completeError(Exception('weekly down'));
    ideas.pending.single.completeError(Exception('ideas down'));
    await t.pump(const Duration(milliseconds: 50));
    await refresh;
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(t.takeException(), isNull);
  });
}
