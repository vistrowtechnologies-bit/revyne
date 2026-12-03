import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/google_reviews_repository.dart';
import 'package:revyne_app/features/home/google_reconnect_banner.dart';

Widget host(Future<GoogleReviewsPage> Function() reviews, {VoidCallback? onReconnect}) => ProviderScope(
      overrides: [googleReviewsProvider.overrideWith((ref) => reviews())],
      child: MaterialApp(home: Scaffold(body: ListView(children: [GoogleReconnectBanner(onReconnect: onReconnect)]))),
    );

void main() {
  testWidgets('shows when Google access expired and the button reconnects', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(
      () => Future<GoogleReviewsPage>.error(const GoogleReviewsException('Google access expired.', block: ReviewsBlock.reconnect)),
      onReconnect: () => taps++,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Google access expired'), findsOneWidget);
    expect(find.textContaining('not zeros'), findsOneWidget);
    await tester.tap(find.text('Reconnect'));
    expect(taps, 1);
  });

  testWidgets('hidden for other errors and for good data', (tester) async {
    await tester.pumpWidget(host(() => Future<GoogleReviewsPage>.error(const GoogleReviewsException('Something went wrong.'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('google-reconnect-banner')), findsNothing);
    await tester.pumpWidget(host(() async => const GoogleReviewsPage(reviews: [])));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('google-reconnect-banner')), findsNothing);
  });

  testWidgets('no overflow at 360x640 with large text', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
      child: host(() => Future<GoogleReviewsPage>.error(const GoogleReviewsException('x', block: ReviewsBlock.reconnect))),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
