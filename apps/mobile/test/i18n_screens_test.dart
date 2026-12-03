import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/i18n/app_language.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/core/theme/theme.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/shell/app_drawer.dart';
import 'package:revyne_app/features/shell/home_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
}

class _AuthRepo extends Fake implements AuthRepository {}

const _biz = Business(id: 'b', ownerId: 'u', name: 'Acme', publicSlug: 'a');

Future<void> _loadFont() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

List<Override> _overrides(AppLanguage lang) => [
      appLanguageProvider.overrideWith(() => _FixedLang(lang)),
      supabaseProvider.overrideWithValue(_Client()),
      authRepositoryProvider.overrideWithValue(_AuthRepo()),
      myPhotoUrlProvider.overrideWith((ref) async => null),
      myBusinessProvider.overrideWith((ref) async => _biz),
      subscriptionProvider.overrideWith((ref) async => null),
      gbpProfileProvider.overrideWith((ref) async => const ProfileView(profile: GbpProfile(title: 'Acme', description: 'd', phone: '+91 1', website: 'https://a.in', hours: [DayHours('MONDAY', '10:00', '19:00')], specialHours: [], primaryCategory: 'Salon'), score: 50, items: [])),
      gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
    ];

class _FixedLang extends AppLanguageNotifier {
  _FixedLang(this.initial);
  final AppLanguage initial;
  @override
  AppLanguage build() => initial;
}

Widget _shell(AppLanguage lang, {double scale = 1.0}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(navigationShell: shell),
        branches: [
          for (final p in ['/home', '/reviews', '/get-reviews', '/google', '/account'])
            StatefulShellBranch(routes: [GoRoute(path: p, builder: (_, _) => Scaffold(body: Text('body $p')))]),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: _overrides(lang),
    child: MaterialApp.router(
      theme: RevyneTheme.light(),
      routerConfig: router,
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
    ),
  );
}

Widget _drawerHost({double scale = 1.0}) => MaterialApp(
      theme: RevyneTheme.light(),
      builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
      home: Scaffold(
        drawer: const AppDrawer(),
        body: Builder(builder: (context) => TextButton(onPressed: () => Scaffold.of(context).openDrawer(), child: const Text('open'))),
      ),
    );

Widget _account({List<Override> extra = const [], double scale = 1.0, AppLanguage? lang}) => ProviderScope(
      overrides: [..._overrides(lang ?? AppLanguage.en).skip(lang == null ? 1 : 0), ...extra],
      child: MaterialApp(
        theme: RevyneTheme.light(),
        builder: (context, c) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: c!),
        home: const AccountScreen(),
      ),
    );

void size(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(_loadFont);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('bottom tabs switch to Hindi and back; test keys stay English', (tester) async {
    size(tester, 360, 800);
    await tester.pumpWidget(_shell(AppLanguage.en));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeShell)));
    for (final l in ['Home', 'Reviews', 'Get Reviews', 'Posts', 'Photos']) {
      expect(find.text(l), findsWidgets);
    }
    await container.read(appLanguageProvider.notifier).set(AppLanguage.hi);
    await tester.pumpAndSettle();
    for (final l in ['होम', 'रिव्यू', 'रिव्यू पाएँ', 'पोस्ट', 'फ़ोटो']) {
      expect(find.text(l), findsWidgets, reason: l);
    }
    expect(find.text('Photos'), findsNothing);
    expect(find.byKey(const Key('tab-Posts')), findsOneWidget);
    await container.read(appLanguageProvider.notifier).set(AppLanguage.en);
    await tester.pumpAndSettle();
    expect(find.text('Photos'), findsWidgets);
    expect(find.text('पोस्ट'), findsNothing);
  });

  testWidgets('drawer rows switch to Hindi where a key exists', (tester) async {
    size(tester, 360, 800);
    await tester.pumpWidget(ProviderScope(overrides: _overrides(AppLanguage.hi), child: _drawerHost()));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (final l in ['Google प्रोफ़ाइल', 'रिपोर्ट', 'Google आँकड़े', 'कीवर्ड', 'मेरा प्लान', 'पसंद', 'जवाब के टेम्पलेट', 'गतिविधि का रिकॉर्ड', 'अकाउंट', 'साइन आउट']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    expect(find.text('Saved replies'), findsNothing, reason: 'the web draft now has a Hindi subtitle');
    expect(find.text('Reports'), findsNothing);
  });

  testWidgets('drawer renders English exactly when language is English', (tester) async {
    size(tester, 360, 800);
    await tester.pumpWidget(ProviderScope(overrides: _overrides(AppLanguage.en), child: _drawerHost()));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (final it in drawerItems()) {
      expect(find.text(it.title), findsOneWidget);
      expect(find.text(it.subtitle), findsOneWidget);
    }
    expect(find.text('Sign out'), findsOneWidget);
  });

  group('Account language row', () {
    testWidgets('shows the current language, opens the sheet with tick and beta note, picking Hindi applies, closes and saves', (tester) async {
      size(tester, 420, 4200);
      await tester.pumpWidget(_account());
      await tester.pumpAndSettle();
      expect(find.text('App language'), findsOneWidget);
      expect(find.text('English'), findsOneWidget); // row value

      await tester.tap(find.text('App language'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('language-en')), findsOneWidget);
      expect(find.byKey(const Key('language-hi')), findsOneWidget);
      expect(find.text('Hindi (beta)'), findsOneWidget);
      expect(find.text('Hindi is a beta: some screens are still in English, and the wording is being checked.'), findsOneWidget);
      // Tick on English only.
      expect(find.descendant(of: find.byKey(const Key('language-en')), matching: find.byKey(const Key('language-tick'))), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('language-hi')), matching: find.byKey(const Key('language-tick'))), findsNothing);
      // 48 dp rows.
      expect(tester.getSize(find.byKey(const Key('language-hi'))).height, greaterThanOrEqualTo(48));

      await tester.tap(find.byKey(const Key('language-hi')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('language-hi')), findsNothing, reason: 'sheet closed');
      // Page now in Hindi.
      expect(find.text('ऐप की भाषा'), findsOneWidget);
      expect(find.text('Hindi (beta)'), findsOneWidget); // row value
      expect((await SharedPreferences.getInstance()).getString('app_language'), 'hi');

      // Reopen: tick has moved, note is the Hindi one; choose English again.
      await tester.tap(find.text('ऐप की भाषा'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('language-hi')), matching: find.byKey(const Key('language-tick'))), findsOneWidget);
      expect(find.text('हिन्दी अभी बीटा है: कुछ स्क्रीन अभी अंग्रेज़ी में हैं, और शब्दों की जाँच चल रही है।'), findsOneWidget);
      await tester.tap(find.byKey(const Key('language-en')));
      await tester.pumpAndSettle();
      expect(find.text('App language'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString('app_language'), 'en');
    });

    testWidgets('Account labels switch to Hindi', (tester) async {
      size(tester, 420, 4200);
      await tester.pumpWidget(_account(lang: AppLanguage.hi));
      await tester.pumpAndSettle();
      for (final l in ['अकाउंट', 'ऐप का रंग', 'महीने की रिपोर्ट', 'जवाब के टेम्पलेट', 'गतिविधि का रिकॉर्ड', 'पसंद', 'मेरा प्लान', 'प्राइवेसी पॉलिसी', 'सेवा की शर्तें', 'अकाउंट डिलीट करें', 'साइन आउट']) {
        expect(find.text(l), findsWidgets, reason: l);
      }
    });
  });

  group('Hindi does not overflow', () {
    for (final (w, h) in [(360.0, 800.0), (360.0, 640.0)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('tabs at ${w}x$h, text scale $scale', (tester) async {
          size(tester, w, h);
          await tester.pumpWidget(_shell(AppLanguage.hi, scale: scale));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          for (final l in ['होम', 'रिव्यू', 'रिव्यू पाएँ', 'पोस्ट', 'फ़ोटो']) {
            final box = tester.getRect(find.text(l).first);
            expect(box.left, greaterThanOrEqualTo(0), reason: l);
            expect(box.right, lessThanOrEqualTo(w), reason: l);
            expect(box.width, lessThanOrEqualTo(w / 5 + 0.5), reason: '$l stays in its tab slot');
          }
        });

        testWidgets('drawer at ${w}x$h, text scale $scale', (tester) async {
          size(tester, w, h);
          await tester.pumpWidget(ProviderScope(overrides: _overrides(AppLanguage.hi), child: _drawerHost(scale: scale)));
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final drawer = tester.getRect(find.byType(Drawer));
          for (final it in drawerItems()) {
            final tile = find.byKey(Key('drawer-${it.key}'));
            await tester.ensureVisible(tile);
            await tester.pumpAndSettle();
            final texts = find.descendant(of: tile, matching: find.byType(Text));
            for (final t in texts.evaluate()) {
              final r = tester.getRect(find.byElementPredicate((e) => e == t));
              expect(r.right, lessThanOrEqualTo(drawer.right), reason: '${it.key} inside the drawer');
            }
          }
        });

        testWidgets('account page at ${w}x$h, text scale $scale', (tester) async {
          size(tester, w, h);
          await tester.pumpWidget(_account(lang: AppLanguage.hi, scale: scale));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
