import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/posts/post_data.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';
import 'package:revyne_app/features/posts/posts_screen.dart';

final testClient = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));
final soon = DateTime.now().add(const Duration(days: 3));

Widget host({List<Suggestion> ideas = const [], List<ScheduledPost> scheduled = const [], List<GbpPost> posts = const []}) => ProviderScope(
      overrides: [
        supabaseProvider.overrideWithValue(testClient),
        notificationsProvider.overrideWith((ref) async => <AppNotification>[]),
        myPhotoUrlProvider.overrideWith((ref) async => null),
        postIdeasProvider.overrideWith((ref) async => ideas),
        weeklyIdeaProvider.overrideWith((ref) async => null),
        scheduledPostsProvider.overrideWith((ref) async => scheduled),
        gbpPostsProvider.overrideWith((ref) async => posts),
      ],
      child: const MaterialApp(home: PostsScreen()),
    );

Future<void> tapChip(WidgetTester t, String label) async {
  await t.tap(find.text(label).first);
  await t.pumpAndSettle();
}

void main() {
  final sched = ScheduledPost(id: 's1', type: PostType.update, summary: 'Diwali sale starts', publishAt: soon, status: 'pending');
  final failed = ScheduledPost(id: 'f1', type: PostType.update, summary: 'Failed caption', publishAt: DateTime.now().subtract(const Duration(days: 1)), status: 'failed');
  final live = GbpPost(name: 'p1', type: PostType.update, summary: 'Live caption', state: 'LIVE', createdAt: DateTime.now());
  final rejected = GbpPost(name: 'p2', type: PostType.update, summary: 'Rejected caption', state: 'REJECTED', createdAt: DateTime.now());

  testWidgets('chips switch lists; empty states; no countdown text', (t) async {
    await t.pumpWidget(host(ideas: [Suggestion(id: 'i', topic: 'Festival offer', summary: 'Tell people', status: 'new')], scheduled: [sched], posts: [live]));
    await t.pumpAndSettle();
    expect(find.text('Create post'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.textContaining('Festival offer'), findsWidgets);

    await tapChip(t, 'Rejected');
    expect(find.text('No rejected ideas'), findsOneWidget);

    await tapChip(t, 'Scheduled');
    expect(find.text('Diwali sale starts'), findsOneWidget);
    expect(find.textContaining('Scheduled for'), findsOneWidget);

    await tapChip(t, 'Posted');
    expect(find.text('Live caption'), findsOneWidget);
    expect(find.textContaining('Posted '), findsWidgets);
    expect(find.text('1 post'), findsOneWidget);

    await tapChip(t, 'Not posted');
    expect(find.text('Nothing here'), findsOneWidget);

    expect(find.textContaining('countdown', findRichText: true), findsNothing);
    expect(find.textContaining('in 2 hours'), findsNothing);
  });

  testWidgets('empty scheduled list shows icon, title and hint', (t) async {
    await t.pumpWidget(host());
    await t.pumpAndSettle();
    await tapChip(t, 'Scheduled');
    expect(find.text('No scheduled posts'), findsOneWidget);
    expect(find.text('Tap Create post to write one.'), findsOneWidget);
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
  });

  testWidgets('Not posted shows failed (with Retry) and rejected in red text', (t) async {
    await t.pumpWidget(host(scheduled: [failed], posts: [rejected]));
    await t.pumpAndSettle();
    await tapChip(t, 'Not posted');
    expect(find.text('Failed'), findsOneWidget);
    expect(find.widgetWithText(CardActionButton, 'Retry'), findsOneWidget);
    expect(find.text("Google didn't accept this post"), findsOneWidget);
    final style = t.widget<Text>(find.text('Failed')).style!;
    expect(style.color, const Color(0xFFD02F35));
  });

  testWidgets('Retry asks before sending to Google and Not now sends nothing', (t) async {
    await t.pumpWidget(host(scheduled: [failed]));
    await t.pumpAndSettle();
    await tapChip(t, 'Not posted');
    await t.tap(find.widgetWithText(CardActionButton, 'Retry'));
    await t.pumpAndSettle();
    expect(find.text('Post this on Google now?'), findsOneWidget);
    await t.tap(find.text('Not now'));
    await t.pumpAndSettle();
    expect(find.text('Post this on Google now?'), findsNothing);
    expect(find.textContaining('Trying again'), findsNothing);
  });

  testWidgets('Posted date popover filters and the count pill follows', (t) async {
    final old = GbpPost(name: 'old', type: PostType.update, summary: 'Old', state: 'LIVE', createdAt: DateTime.now().subtract(const Duration(days: 200)));
    await t.pumpWidget(host(posts: [live, old]));
    await t.pumpAndSettle();
    await tapChip(t, 'Posted');
    expect(find.text('2 posts'), findsOneWidget);
    await t.tap(find.text('All time'));
    await t.pumpAndSettle();
    await t.tap(find.text('Last 3 months').last);
    await t.pumpAndSettle();
    expect(find.text('1 post'), findsOneWidget);
  });

  testWidgets('tapping a scheduled card opens an editable detail with its buttons', (t) async {
    await t.pumpWidget(host(scheduled: [sched]));
    await t.pumpAndSettle();
    await tapChip(t, 'Scheduled');
    await t.tap(find.text('Diwali sale starts'));
    await t.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Cancel this post'), findsOneWidget);
  });

  testWidgets('live post detail is read-only with Delete post', (t) async {
    await t.pumpWidget(host(posts: [live]));
    await t.pumpAndSettle();
    await tapChip(t, 'Posted');
    await t.tap(find.text('Live caption'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Delete post'), findsOneWidget);
    await t.tap(find.text('Delete post'));
    await t.pumpAndSettle();
    expect(find.text('Delete this post?'), findsOneWidget);
  });

  testWidgets('failed detail offers Retry and Cancel this post', (t) async {
    await t.pumpWidget(host(scheduled: [failed]));
    await t.pumpAndSettle();
    await tapChip(t, 'Not posted');
    await t.tap(find.text('Failed caption'));
    await t.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Cancel this post'), findsOneWidget);
  });
}
