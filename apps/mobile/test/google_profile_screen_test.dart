import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/theme/theme.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_profile/google_profile_screen.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';

Business business({required bool verified}) => Business(
      id: 'b1',
      ownerId: 'u1',
      name: 'Swamy Kripa',
      publicSlug: 'swamy-kripa',
      city: 'Hyderabad',
      address: '12 MG Road',
      phone: '+91 88559 67773',
      category: 'Metal fabricator',
      verifiedAt: verified ? DateTime(2026, 11, 1) : null,
    );

final view = ProfileView(
  profile: GbpProfile(
    title: 'Swamy Kripa',
    description: 'Quality metal fabrication.',
    phone: '+91 88559 67773',
    website: 'https://example.com',
    hours: [for (final d in weekDays) DayHours(d, '10:00', '19:00')],
    specialHours: const [],
    primaryCategory: 'Metal fabricator',
    additionalCategories: const ['Welder'],
    googleUpdated: true,
    mapsUri: 'https://maps.google.com/?cid=1',
  ),
  score: 72,
  items: const [],
);

Future<void> loadAppFont() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<void> pumpScreen(WidgetTester tester, {required bool verified, double width = 360, double height = 800}) async {
  await loadAppFont(); // the real font, so line widths match the phone
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const GoogleProfileScreen())]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      myBusinessProvider.overrideWith((ref) async => business(verified: verified)),
      gbpProfileProvider.overrideWith((ref) async => view),
    ],
    child: MaterialApp.router(
      theme: RevyneTheme.light(),
      routerConfig: router,
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: c!),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('connected: one profile card, no repeated stats, reviews, posts or photos sections', (tester) async {
    await pumpScreen(tester, verified: true);
    expect(find.text('Swamy Kripa'), findsOneWidget); // the profile card only, no second banner
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Connect Google Profile'), findsNothing);
    expect(find.text('What you unlock'), findsNothing);
    for (final t in ['Google stats', 'Google reviews', 'Posts', 'Photos']) {
      expect(find.text(t), findsNothing, reason: t);
      expect(find.text(t.toUpperCase()), findsNothing, reason: t);
    }
    expect(find.text('On Google'), findsOneWidget);
    expect(find.text('Rewrite with AI'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Phone'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Phone'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Category'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Metal fabricator, Welder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('connected at 360x640 and text scale 1.3: no overflow', (tester) async {
    await pumpScreen(tester, verified: true, height: 640);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('not connected: Connect button and the unlock list', (tester) async {
    await pumpScreen(tester, verified: false);
    expect(find.text('Connect Google Profile'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('WHAT YOU UNLOCK'), findsOneWidget);
    expect(find.text('Google reviews & AI replies'), findsOneWidget);
    expect(find.text('Rewrite with AI'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
