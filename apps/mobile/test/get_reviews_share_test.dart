import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/get_reviews/country_picker.dart';
import 'package:revyne_app/features/get_reviews/get_reviews_screen.dart';
import 'package:revyne_app/features/get_reviews/phone.dart';
import 'package:revyne_app/features/get_reviews/review_link_card.dart';
import 'package:revyne_app/features/get_reviews/review_requests_list.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';
import 'package:revyne_app/features/reviews/reviews_repository.dart';

class _EmptyRepo implements ReviewRequestsRepository {
  @override
  Future<List<ReviewRequest>> list(String businessId) async => [];
  @override
  Future<void> add({required String businessId, required String phone, required String country, String? name}) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  final business = Business.fromJson({'id': 'b', 'owner_id': 'u', 'name': 'Sharma Sweets', 'public_slug': 'abc123def456'});
  final now = DateTime.utc(2026, 11, 28, 12);
  ReviewVisit visit(String id, int daysAgo, {bool google = false}) => ReviewVisit(id: id, createdAt: now.subtract(Duration(days: daysAgo)), openedGoogle: google);

  group('share', () {
    test('wa.me url carries the encoded message and link, no stars', () {
      final uri = shareReviewLinkUri(business);
      expect(uri.host, 'wa.me');
      expect(uri.path, '/');
      final text = uri.queryParameters['text']!;
      expect(text, reviewRequestMessage(business));
      expect(text, contains('Sharma Sweets'));
      expect(text, contains('/r/abc123def456'));
      expect(text.toLowerCase(), isNot(contains('star')));
      expect(Uri.parse(uri.toString()).queryParameters['text'], text);
      expect(uri.toString(), isNot(contains(' ')));
    });

    testWidgets('failed launch copies the link and shows the snackbar', (tester) async {
      String? clip;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') clip = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }))));
      Uri? seen;
      final ok = await shareReviewLink(ctx, business, launch: (u) async {
        seen = u;
        return false;
      });
      await tester.pump();
      expect(ok, isFalse);
      expect(seen!.host, 'wa.me');
      expect(clip, contains('/r/abc123def456'));
      expect(find.text('Could not open WhatsApp. Link copied instead.'), findsOneWidget);
    });

    testWidgets('successful launch shows no snackbar', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }))));
      final ok = await shareReviewLink(ctx, business, launch: (u) async => true);
      await tester.pump();
      expect(ok, isTrue);
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  group('country order', () {
    test('pinned five first, rest A to Z, no duplicates', () {
      final list = pickerCountries;
      expect(list.take(5).map((c) => c.code), ['IN', 'US', 'GB', 'AE', 'AU']);
      final rest = list.skip(5).map((c) => c.name).toList();
      expect(rest, [...rest]..sort());
      expect(list.map((c) => c.code).toSet().length, list.length);
      expect(list.length, countries.length);
    });

    test('search still filters pinned ones', () {
      expect(filterCountries('united').map((c) => c.code), ['US', 'GB', 'AE']);
      expect(filterCountries('+44').map((c) => c.code), ['GB']);
      expect(filterCountries('austral').map((c) => c.code), ['AU']);
    });

    testWidgets('sheet shows Popular and All countries headers', (tester) async {
      await tester.pumpWidget(ProviderScope(child: MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showCountryPicker(c, value: 'IN'), child: const Text('go')))))));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('POPULAR'), findsOneWidget);
      expect(find.text('ALL COUNTRIES'), findsOneWidget);
      expect(find.text('India'), findsOneWidget);
    });
  });

  group('empty log', () {
    testWidgets('icon, bold line and hint', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [reviewRequestsRepositoryProvider.overrideWithValue(_EmptyRepo()), myBusinessProvider.overrideWith((ref) async => business)],
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: ReviewRequestsList(business: business)))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Start collecting reviews'), findsOneWidget);
      expect(find.text('Send your first request on WhatsApp above.'), findsOneWidget);
      expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
      expect(tester.widget<Text>(find.text('Start collecting reviews')).style!.fontWeight, FontWeight.w800);
    });
  });

  group('visits', () {
    test('stats count the last 7 days only', () {
      final s = linkVisitStats([visit('a', 1, google: true), visit('b', 3), visit('c', 10, google: true)], now);
      expect(s.visits, 2);
      expect(s.wentToGoogle, 1);
    });
  });

  group('screen', () {
    Future<void> pump(WidgetTester tester, Size size, double scale, {List<Uri>? launched}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          reviewRequestsRepositoryProvider.overrideWithValue(_EmptyRepo()),
          myBusinessProvider.overrideWith((ref) async => business),
          reviewVisitsProvider.overrideWith((ref) async => [visit('a', 1, google: true), visit('b', 2)]),
        ],
        child: MaterialApp(
          builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: GetReviewsScreen(header: const SizedBox(height: 48), now: now, shareLaunch: (u) async {
            launched?.add(u);
            return true;
          }),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('shows link visits, settings row and Share', (tester) async {
      final launched = <Uri>[];
      await pump(tester, const Size(360, 800), 1.0, launched: launched);
      expect(find.text('Link visits this week: 2 · 1 went to Google'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Review page settings'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Review page settings'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('share-link-button')), -200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const ValueKey('share-link-button')));
      await tester.pump();
      expect(launched.single.host, 'wa.me');
      expect(find.text('Copy link'), findsOneWidget);
    });

    for (final size in const [Size(360, 800), Size(360, 640)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} scale $scale', (tester) async {
          await pump(tester, size, scale);
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Start collecting reviews'), findsOneWidget);
        });
      }
    }
  });
}
