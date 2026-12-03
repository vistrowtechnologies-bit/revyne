import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/reviews/reviews_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';
import 'package:revyne_app/features/google_reviews/reply_settings_sheet.dart';
import 'package:revyne_app/features/reviews/reviews_screen.dart';

final testClient = SupabaseClient(
  'http://localhost:54321',
  'test-anon-key',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
);

void main() {
  testWidgets('Ask for reviews pill on the Reviews tab goes to Get Reviews', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/reviews',
      routes: [
        GoRoute(path: '/reviews', builder: (_, _) => const ReviewsScreen()),
        GoRoute(
          path: '/get-reviews',
          builder: (_, _) => const Scaffold(body: Text('get reviews page')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseProvider.overrideWithValue(testClient),
          notificationsProvider.overrideWith(
            (ref) async => <AppNotification>[],
          ),
          myPhotoUrlProvider.overrideWith((ref) async => null),
          myBusinessProvider.overrideWith((ref) async => null),
          privateFeedbackProvider.overrideWith(
            (ref) async => <PrivateFeedback>[],
          ),
          googleReviewsProvider.overrideWith(
            (ref) async => const GoogleReviewsPage(reviews: []),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ask for reviews'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Ask for reviews'));
    await tester.pumpAndSettle();
    expect(find.text('get reviews page'), findsOneWidget);
  });

  testWidgets(
    'reply settings: Save stays pinned, no overflow at 360x800 and 360x640, text scale 1.0 and 1.3',
    (tester) async {
      for (final (h, scale) in [
        (800.0, 1.0),
        (800.0, 1.3),
        (640.0, 1.0),
        (640.0, 1.3),
      ]) {
        tester.view.physicalSize = Size(360, h);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ReplySettingsSheet(
                      initial: ReplySettings.none,
                      businessName: 'Acme',
                      onSave: (_) async {},
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final save = find.text('Save settings');
        expect(save, findsOneWidget);
        final box = tester.getRect(save);
        expect(box.bottom, lessThanOrEqualTo(h));
        expect(box.top, greaterThan(0));
        // Scrolling the content leaves the Save button where it was.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(save), box, reason: '$h x $scale');
        expect(tester.takeException(), isNull, reason: '$h x $scale');
      }
    },
  );
}
