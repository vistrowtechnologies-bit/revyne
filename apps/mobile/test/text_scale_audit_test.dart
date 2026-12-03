import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/core/theme/theme.dart';
import 'package:revyne_app/features/activity/activity_screen.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/get_reviews/get_reviews_screen.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';
import 'package:revyne_app/features/google_content/create_post_screen.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_profile/google_profile_screen.dart';
import 'package:revyne_app/features/google_profile/profile_editors.dart';
import 'package:revyne_app/features/google_profile/profile_panel.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/google_reviews/reply_sheet.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/insights/insights_repository.dart';
import 'package:revyne_app/features/insights/insights_screen.dart';
import 'package:revyne_app/features/insights/keyword_advice.dart';
import 'package:revyne_app/features/insights/keywords_screen.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/photos/add_photo_sheet.dart';
import 'package:revyne_app/features/photos/photo_categories.dart';
import 'package:revyne_app/features/photos/photo_providers.dart';
import 'package:revyne_app/features/photos/photos_screen.dart';
import 'package:revyne_app/features/poster/poster_studio_screen.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';
import 'package:revyne_app/features/posts/post_data.dart';
import 'package:revyne_app/features/posts/post_filters.dart';
import 'package:revyne_app/features/posts/posts_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/reviews/reviews_repository.dart';
import 'package:revyne_app/features/reviews/reviews_screen.dart';
import 'package:revyne_app/features/templates/reply_templates.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Text-size audit: the main owner screens at 360x640 dp with the phone's font
/// size turned up (1.3), and the same screens at 1.6 as a stress check.
/// The real Plus Jakarta Sans is loaded, so line widths match the phone.
/// A failure here is a RenderFlex overflow (a number or button pushed off screen).
///
/// Not hosted here: nothing in the audited folders was skipped; pickers that
/// open the system gallery or camera cannot run in a test and are not covered.

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

const _business = Business(
  id: 'b1',
  ownerId: 'u1',
  name: 'Swamy Kripa Fabrication and Interiors',
  publicSlug: 'swamy-kripa',
  city: 'Hyderabad',
  address: '12-3-456, Long Road Name, Opposite The Big Temple, Hyderabad 500001',
  phone: '+91 88559 67773',
  category: 'Metal fabricator',
  verifiedAt: null,
);

final _verified = Business(
  id: 'b1',
  ownerId: 'u1',
  name: _business.name,
  publicSlug: _business.publicSlug,
  city: _business.city,
  address: _business.address,
  phone: _business.phone,
  category: _business.category,
  verifiedAt: DateTime(2026, 11, 1),
);

const _longReview =
    'Very good service and the team was really helpful throughout the whole job. The gate was fitted on time and the finish is excellent. Would recommend to everyone in Hyderabad.';

final _reviews = [
  GoogleReview(id: 'r1', rating: 5, comment: _longReview, createdAt: DateTime(2026, 11, 20), reviewer: 'Venkata Subrahmanyam Chakravarthy'),
  GoogleReview(id: 'r2', rating: 3, comment: 'Okay.', createdAt: DateTime(2026, 11, 18), reviewer: 'Priya', reply: 'Thank you for your feedback, Priya!', repliedAt: DateTime(2026, 11, 19)),
  GoogleReview(id: 'r3', rating: 1, comment: '', createdAt: DateTime(2026, 11, 10)),
];

final _profile = ProfileView(
  profile: GbpProfile(
    title: _business.name,
    description: 'Quality metal fabrication for homes, shops and offices across Hyderabad. Gates, grills, railings and staircases made to order.',
    phone: '+91 88559 67773',
    website: 'https://www.swamykripa-fabrication-and-interiors.example.com/home',
    hours: [for (final d in weekDays) DayHours(d, '10:00', '19:00')],
    specialHours: const [SpecialDay(date: '2026-12-25', closed: true), SpecialDay(date: '2026-12-31', closed: false, open: '10:00', close: '14:00')],
    primaryCategory: 'Metal fabricator',
    additionalCategories: const ['Welder', 'Interior designer'],
    hasPendingEdits: true,
    googleUpdated: true,
    mapsUri: 'https://maps.google.com/?cid=1',
  ),
  score: 72,
  items: const [
    ScoreItem(key: 'description', label: 'Write a description of your business', earned: 0, max: 15, tip: 'Tell people what you do in a few words.', action: ScoreAction.description),
    ScoreItem(key: 'hours', label: 'Add your opening hours', earned: 0, max: 10, tip: 'Open and close times for every day.', action: ScoreAction.hours),
    ScoreItem(key: 'photos', label: 'Add at least 3 photos of each kind', earned: 4, max: 20, action: ScoreAction.photos),
    ScoreItem(key: 'reply', label: 'Reply to every review', earned: 20, max: 20),
  ],
);

final _insights = Insights(
  days: 28,
  start: DateTime(2026, 10, 8),
  end: DateTime(2026, 11, 4),
  totals: const InsightTotals(searchViews: 12034, mapsViews: 8870, calls: 129, directions: 86, websiteClicks: 40, chats: 11),
  previous: const InsightTotals(searchViews: 10000, mapsViews: 6000, calls: 120),
  daily: [for (var i = 0; i < 28; i++) InsightDay(DateTime(2026, 10, 8 + i), 10 + i * 3, i % 5)],
  keywords: const [
    SearchKeyword('fabrication and interior works near me', count: 420),
    SearchKeyword('gate fabricator', below: 15),
  ],
);

final _advice = KeywordAdvice(
  gaps: const [
    KeywordGap(keyword: 'stainless steel staircase railing', count: 120, missing: 'both', reason: 'Not written in your description or posts.'),
    KeywordGap(keyword: 'gate fabricator', below: 15, missing: 'description'),
  ],
  covered: const [
    KeywordGap(keyword: 'fabrication', count: 60, inDescription: true, inPosts: true),
    KeywordGap(keyword: 'grills', below: 15, inDescription: true, inPosts: true),
  ],
  skippedBrand: const ['swamy kripa'],
  postsChecked: 5,
  keywordsSeen: 4,
);

Future<void> _loadFont() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

List<Override> _overrides({Business? business}) => [
      supabaseProvider.overrideWithValue(_client),
      notificationsProvider.overrideWith((ref) async => [
            AppNotification(id: 1, kind: 'review', title: 'New 5-star review from Venkata Subrahmanyam', body: 'Very good service and the team was really helpful throughout the whole job.', route: '/reviews', createdAt: DateTime.now()),
            AppNotification(id: 2, kind: 'post', title: 'Post rejected', body: 'Google did not accept this post.', route: '/posts', createdAt: DateTime.now(), readAt: DateTime.now()),
          ]),
      myPhotoUrlProvider.overrideWith((ref) async => null),
      myBusinessProvider.overrideWith((ref) async => business ?? _verified),
      privateFeedbackProvider.overrideWith((ref) async => [
            PrivateFeedback(id: 'f1', message: 'The delivery was late and nobody called us to say so, even though we asked twice.', createdAt: DateTime.now(), rating: 2, contactName: 'Venkata Subrahmanyam', contact: '+91 98765 43210'),
          ]),
      reviewVisitsProvider.overrideWith((ref) async => const <ReviewVisit>[]),
      googleReviewsProvider.overrideWith((ref) async => GoogleReviewsPage(reviews: _reviews, averageRating: 4.2, totalCount: 1234)),
      reviewRequestsProvider.overrideWith((ref) async => [
            ReviewRequest(id: 'q1', phone: '919000000001', country: 'IN', createdAt: DateTime.now(), name: 'Venkata Subrahmanyam Chakravarthy'),
            ReviewRequest(id: 'q2', phone: '919000000002', country: 'IN', createdAt: DateTime.now()),
          ]),
      activityProvider.overrideWith((ref) async => [
            ActivityEntry('profile_edit', 'specialHours', DateTime.now()),
            ActivityEntry('post_scheduled', 'OFFER', DateTime.now().subtract(const Duration(days: 1))),
            ActivityEntry('photo_added', 'AT_WORK', DateTime.now().subtract(const Duration(days: 3))),
          ]),
      replyTemplatesProvider.overrideWith((ref) async => const [
            ReplyTemplate(id: 't1', title: 'Thank you for a long and detailed review', body: 'Thank you, {name}! We\'re glad you chose {business} and hope to see you again soon. Come back any time.'),
          ]),
      gbpProfileProvider.overrideWith((ref) async => _profile),
      insightsProvider.overrideWith((ref, range) async => _insights),
      keywordAdviceProvider.overrideWith((ref) async => _advice),
      postIdeasProvider.overrideWith((ref) async => [Suggestion(id: 'i', topic: 'Festival offer for the upcoming Diwali season', summary: 'Tell people about your Diwali discount on gates and grills.', status: 'new')]),
      weeklyIdeaProvider.overrideWith((ref) async => null),
      scheduledPostsProvider.overrideWith((ref) async => [
            ScheduledPost(id: 's1', type: PostType.offer, title: 'Diwali offer on every gate', summary: 'Diwali sale starts', publishAt: DateTime.now().add(const Duration(days: 3)), status: 'pending'),
            ScheduledPost(id: 'f1', type: PostType.update, summary: 'Failed caption', publishAt: DateTime.now().subtract(const Duration(days: 1)), status: 'failed', error: 'Google access expired. Connect again.'),
          ]),
      gbpPostsProvider.overrideWith((ref) async => [GbpPost(name: 'p1', type: PostType.update, summary: 'Live caption', state: 'LIVE', createdAt: DateTime.now())]),
      allGbpPhotosProvider.overrideWith((ref) async => PhotoGroups.from([GbpPhoto(name: 'e1', url: 'http://127.0.0.1/e1.jpg', category: 'EXTERIOR'), GbpPhoto(name: 'l1', url: 'http://127.0.0.1/l1.jpg', category: 'LOGO')])),
    ];

Widget _host(Widget child, double scale, {Business? business}) {
  final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => child)]);
  return ProviderScope(
    overrides: _overrides(business: business),
    child: MaterialApp.router(
      theme: RevyneTheme.light(),
      routerConfig: router,
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
    ),
  );
}

/// A button that opens [sheet] as a bottom sheet, like the app does.
Widget _sheetHost(Widget sheet) => Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => sheet),
          child: const Text('open'),
        ),
      ),
    );

void main() {
  setUpAll(_loadFont);

  final screens = <String, Widget Function()>{
    'Get Reviews': () => const GetReviewsScreen(),
    'Photos': () => const Scaffold(body: PhotosScreen()),
    'Posts': () => const PostsScreen(),
    'Post detail (scheduled)': () => PostDetailScreen(
        item: PostItem.fromScheduled(ScheduledPost(id: 's1', type: PostType.offer, title: 'Diwali offer on every gate', summary: 'Diwali sale starts today for everyone in town', publishAt: DateTime.now().add(const Duration(days: 3)), status: 'pending'))),
    'Post detail (failed)': () => PostDetailScreen(
        item: PostItem.fromScheduled(ScheduledPost(id: 'f1', type: PostType.update, summary: 'Failed caption', publishAt: DateTime.now().subtract(const Duration(days: 1)), status: 'failed', error: 'Google access expired. Please connect your Google profile again.'))),
    'Post detail (idea)': () => PostDetailScreen(item: PostItem.fromIdea(Suggestion(id: 'i', topic: 'Festival offer for the upcoming Diwali season', summary: 'Tell people about your Diwali discount.', status: 'new'))),
    'Google profile (connected)': () => const GoogleProfileScreen(),
    'Google profile (not connected)': () => const GoogleProfileScreen(),
    'Profile panel': () => Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: const [GoogleProfilePanel()])),
    'Hours editor': () => Scaffold(body: HoursEditor(current: [for (final d in weekDays) DayHours(d, '10:00', '19:00')])),
    'Holiday hours editor': () => const Scaffold(body: HolidayHoursEditor(current: [SpecialDay(date: '2026-12-25', closed: true), SpecialDay(date: '2026-12-31', closed: false, open: '10:00', close: '14:00')])),
    'Description editor': () => const Scaffold(body: DescriptionEditor(current: 'Quality metal fabrication.')),
    'Google stats': () => const InsightsScreen(),
    'Keywords': () => const KeywordsScreen(),
    'Activity log': () => const ActivityScreen(),
    'Reply templates': () => const ReplyTemplatesScreen(),
    'Notifications': () => const NotificationsScreen(),
    'Reviews tab (Google)': () => const ReviewsScreen(),
    'Reply sheet (new)': () => _sheetHost(ReplySheet(review: _reviews[0])),
    'Reply sheet (replied)': () => _sheetHost(ReplySheet(review: _reviews[1])),
    'Add photo sheet': () => _sheetHost(const AddPhotoSheet()),
    'Create post': () => const CreatePostScreen(initialBrief: 'Diwali offer', initialText: 'Our Diwali sale starts today with a discount on every gate and grill.'),
    'Poster studio': () => PosterStudioScreen(render: (spec, {logo, photo}) async => throw StateError('no render in tests'), pickImage: () async => null),
  };

  const expectedText = <String, String>{
    'Get Reviews': 'Get Reviews',
    'Posts': 'Create post',
    'Post detail (scheduled)': 'Diwali',
    'Google profile (connected)': 'Google Score',
    'Profile panel': 'Google Score',
    'Hours editor': 'Opening hours',
    'Google stats': 'people saw your profile',
    'Keywords': 'Keywords',
    'Activity log': 'holiday hours',
    'Reply templates': 'long and detailed',
    'Notifications': 'Venkata',
    'Reviews tab (Google)': 'Google',
    'Create post': 'Diwali',
  };

  for (final scale in const [1.3, 1.6]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} at text scale $scale', (t) async {
        t.view.physicalSize = const Size(360, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final problems = <String>[];
        final oldOnError = FlutterError.onError;
        FlutterError.onError = (d) {
          FlutterError.dumpErrorToConsole(d);
          problems.add(d.exceptionAsString().split('\n').first);
        };
        final notConnected = e.key == 'Google profile (not connected)';
        await t.pumpWidget(_host(e.value(), scale, business: notConnected ? _business : null));
        await t.pump(const Duration(milliseconds: 400));
        await t.pump(const Duration(milliseconds: 400));
        if (e.key.startsWith('Reply sheet') || e.key == 'Add photo sheet') {
          await t.tap(find.text('open'));
          await t.pump(const Duration(milliseconds: 600));
        }
        // The screen really rendered its data (not a skeleton or an error card).
        final seen = expectedText[e.key];
        var sawIt = seen == null || find.textContaining(seen).evaluate().isNotEmpty;
        // Lists build lazily, so scroll to the bottom to lay out everything below the fold too.
        final scrollable = find.byType(Scrollable);
        if (scrollable.evaluate().isNotEmpty && !e.key.startsWith('Reply sheet') && e.key != 'Add photo sheet') {
          for (var i = 0; i < 25; i++) {
            await t.drag(scrollable.first, const Offset(0, -300), warnIfMissed: false);
            await t.pump(const Duration(milliseconds: 100));
            if (!sawIt && find.textContaining(seen!).evaluate().isNotEmpty) sawIt = true;
          }
        }
        FlutterError.onError = oldOnError;
        expect(sawIt, isTrue, reason: '${e.key} did not show "$seen"');
        expect(t.takeException(), isNull);
        expect(problems, isEmpty, reason: '${e.key} at $scale: ${problems.toSet().join(' | ')}');
      });
    }
  }
}
