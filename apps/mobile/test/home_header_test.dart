import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/home/home_header.dart';
import 'package:revyne_app/features/notifications/notifications_screen.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

/// A stand-in for the Home body: pinned header, a greeting, lots of content.
Widget host(ScrollController c, Future<void> Function() onRefresh) => ProviderScope(
    overrides: [
      supabaseProvider.overrideWithValue(_client),
      notificationsProvider.overrideWith((ref) async => <AppNotification>[]),
      myPhotoUrlProvider.overrideWith((ref) async => null),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: CustomScrollView(
              controller: c,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPersistentHeader(pinned: true, delegate: HomeHeaderDelegate(controller: c, businessName: 'Vistrow Technologies')),
                SliverList.list(children: [
                  const SizedBox(height: 80, child: Text('Good afternoon, Abhi')),
                  for (var i = 0; i < 30; i++) SizedBox(height: 100, child: Text('row $i')),
                ]),
              ],
            ),
          ),
        ),
      ),
    ));

double compactOpacity(WidgetTester t) => t.widget<Opacity>(find.byKey(const Key('home-compact-name'))).opacity;

void main() {
  for (final size in const [Size(360, 800), Size(360, 640)]) {
    testWidgets('pinned bar stays, compact name fades in, no overflow at ${size.width}x${size.height}', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final c = ScrollController();
      addTearDown(c.dispose);
      await tester.pumpWidget(host(c, () async {}));
      final topAtRest = tester.getTopLeft(find.byKey(const Key('home-pinned-bar')));
      expect(compactOpacity(tester), 0);
      expect(find.text('Vistrow Technologies'), findsOneWidget);

      c.jumpTo(300);
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(const Key('home-pinned-bar'))), topAtRest);
      expect(tester.getSize(find.byKey(const Key('home-pinned-bar'))).height, homeHeaderHeight);
      expect(compactOpacity(tester), 1);

      c.jumpTo(0);
      await tester.pump();
      expect(compactOpacity(tester), 0);
      expect(tester.takeException(), isNull);
    });
  }

  test('compact opacity ramps between the fade offsets', () {
    expect(compactOpacityFor(0), 0);
    expect(compactOpacityFor(homeCompactFadeStart), 0);
    expect(compactOpacityFor(homeCompactFadeEnd), 1);
    expect(compactOpacityFor(80), closeTo(0.5, 0.001));
  });

  testWidgets('pull down at the top still triggers refresh', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = ScrollController();
    addTearDown(c.dispose);
    var refreshed = 0;
    await tester.pumpWidget(host(c, () async => refreshed++));
    await tester.fling(find.text('row 3'), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(refreshed, 1);
  });

  testWidgets('progress strip clears the raised button overhang by at least 12 dp', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    const stripKey = Key('strip');
    const buttonKey = Key('button');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          // The raised tab button overhangs the top of the tab bar, i.e. the bottom of the body.
          Positioned(bottom: 0, left: 150, width: 60, height: raisedButtonOverhang, child: const SizedBox(key: buttonKey)),
          Positioned(left: 16, right: 16, bottom: progressStripBottom, child: const SizedBox(key: stripKey, height: 52)),
        ]),
      ),
    ));
    final stripBottom = tester.getBottomLeft(find.byKey(stripKey)).dy;
    final buttonTop = tester.getTopLeft(find.byKey(buttonKey)).dy;
    expect(buttonTop - stripBottom, greaterThanOrEqualTo(12));
    expect(tester.getTopLeft(find.byKey(stripKey)).dx, 16);
  });
}
