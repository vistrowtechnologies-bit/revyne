// Account page: ?section= scrolls Plan & billing / Preferences to the top;
// the side-menu rows go there.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/app/router.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/preferences_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/shell/app_drawer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => User(id: 'u1', appMetadata: const {}, userMetadata: const {}, aud: 'authenticated', createdAt: '2026-01-01', email: 'a@b.com');
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
}

class _AuthRepo extends Fake implements AuthRepository {}

final _biz = Business(id: 'b1', ownerId: 'u1', name: 'Acme Salon', publicSlug: 'acme', city: 'Pune');

final _overrides = [
  supabaseProvider.overrideWithValue(_Client()),
  authRepositoryProvider.overrideWithValue(_AuthRepo()),
  myPhotoUrlProvider.overrideWith((ref) async => null),
  myBusinessProvider.overrideWith((ref) async => _biz),
  subscriptionProvider.overrideWith((ref) async => null),
  gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
  gbpProfileProvider.overrideWith((ref) async => const ProfileView(profile: GbpProfile(title: 'Acme', description: '', phone: '', website: '', hours: [], specialHours: []), score: 50, items: [])),
];

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  _phone(tester);
  await tester.pumpWidget(ProviderScope(overrides: _overrides, child: MaterialApp(home: home)));
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, String label) => tester.getRect(find.text(label)).top;
double _viewportTop(WidgetTester tester) => tester.getRect(find.byType(SingleChildScrollView).first).top;

void main() {
  testWidgets('section=plan puts Plan & billing at the top of the page', (tester) async {
    await _pump(tester, const AccountScreen(section: 'plan'));
    expect(tester.takeException(), isNull);
    expect(_top(tester, 'PLAN & BILLING') - _viewportTop(tester), lessThan(60));
  });

  testWidgets('section=preferences opens the Preferences page', (tester) async {
    await _pump(tester, const AccountScreen(section: 'preferences'));
    expect(find.byType(PreferencesScreen), findsOneWidget);
  });

  testWidgets('no section and unknown section leave the profile card on top', (tester) async {
    await _pump(tester, const AccountScreen());
    expect(find.byKey(const Key('account-email')), findsOneWidget);
    final y = _top(tester, 'a@b.com');
    expect(y, lessThan(200));
    await _pump(tester, const AccountScreen(section: 'nonsense'));
    expect(_top(tester, 'a@b.com'), y);
  });

  testWidgets('changing the section on an open page scrolls to the new one', (tester) async {
    _phone(tester);
    final section = ValueNotifier<String?>(null);
    await tester.pumpWidget(ProviderScope(
      overrides: _overrides,
      child: MaterialApp(home: ValueListenableBuilder<String?>(valueListenable: section, builder: (_, s, _) => AccountScreen(section: s))),
    ));
    await tester.pumpAndSettle();
    final planTop = _top(tester, 'PLAN & BILLING');
    section.value = 'plan';
    await tester.pumpAndSettle();
    expect(_top(tester, 'PLAN & BILLING') - _viewportTop(tester), lessThan(60));
    expect(_top(tester, 'PLAN & BILLING'), lessThan(planTop));
  });

  Future<List<String>> tapRow(WidgetTester tester, String key) async {
    _phone(tester);
    final seen = <String>[];
    final router = GoRouter(initialLocation: '/start', routes: [
      GoRoute(
        path: '/start',
        builder: (_, _) => Scaffold(
          drawer: const AppDrawer(),
          body: Builder(builder: (c) => TextButton(onPressed: () => Scaffold.of(c).openDrawer(), child: const Text('open'))),
        ),
      ),
      GoRoute(
        path: Routes.account,
        builder: (_, state) {
          seen.add(state.uri.toString());
          return const SizedBox();
        },
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: _overrides, child: MaterialApp.router(routerConfig: router)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('drawer-$key')));
    await tester.pumpAndSettle();
    return seen;
  }

  testWidgets('drawer My plan opens the My plan page (not the Account route)', (tester) async {
    expect(await tapRow(tester, 'plan'), isEmpty);
    expect(find.text('Plans and prices are coming soon.'), findsOneWidget);
  });
  testWidgets('drawer Preferences opens the Preferences page (not the Account route)', (tester) async {
    expect(await tapRow(tester, 'prefs'), isEmpty);
    expect(find.byType(PreferencesScreen), findsOneWidget);
  });
  testWidgets('drawer Account opens the plain route', (tester) async {
    expect(await tapRow(tester, 'account'), ['/home/account']);
  });
}
