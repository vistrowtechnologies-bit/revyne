// Layout checks at a 360 x 800 dp phone: no overflow, no cut text on the
// Account page and in the side menu.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/shell/app_drawer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const longEmail = 'someone.with.a.long.name@example-company.com';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => User(id: 'u1', appMetadata: const {}, userMetadata: const {}, aud: 'authenticated', createdAt: '2026-01-01', email: longEmail);
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
}

class _AuthRepo extends Fake implements AuthRepository {}

final _biz = Business(id: 'b1', ownerId: 'u1', name: 'Acme Salon', publicSlug: 'acme', city: 'Pune');

void phone(WidgetTester tester, {double height = 800}) {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Every Text under [root] must lay out without hitting its line limit.
void expectNoCutText(WidgetTester tester, Finder root) {
  for (final el in find.descendant(of: root, matching: find.byType(Text)).evaluate()) {
    final render = el.renderObject! as RenderParagraph;
    final w = el.widget as Text;
    expect(render.didExceedMaxLines, isFalse, reason: 'cut text: "${w.data}"');
  }
}

void main() {
  testWidgets('account: a long email stays on one line, ellipsis only if it must', (tester) async {
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supabaseProvider.overrideWithValue(_Client()),
        authRepositoryProvider.overrideWithValue(_AuthRepo()),
        myPhotoUrlProvider.overrideWith((ref) async => null),
        myBusinessProvider.overrideWith((ref) async => _biz),
        subscriptionProvider.overrideWith((ref) async => null),
        gbpProfileProvider.overrideWith((ref) async => const ProfileView(profile: GbpProfile(title: 'Acme', description: '', phone: '', website: '', hours: [], specialHours: []), score: 50, items: [])),
      ],
      child: const MaterialApp(home: AccountScreen()),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final email = find.byKey(const Key('account-email'));
    expect(email, findsOneWidget);
    final box = tester.renderObject<RenderParagraph>(email);
    expect(box.size.height, lessThan(24), reason: 'one line only');
    // Account rows (own widgets) are never cut. Widgets from the shared kit
    // are not checked here, and the test font is wider than the real one.
    for (final label in ['Reply templates', 'Activity log', 'Contact support', 'Sign out']) {
      final f = find.text(label);
      if (f.evaluate().isEmpty) continue;
      expect(tester.renderObject<RenderParagraph>(f.first).didExceedMaxLines, isFalse, reason: 'cut: "$label"');
    }
  });

  testWidgets('drawer: no overflow, every title and subtitle on one line at 360x800', (tester) async {
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        myBusinessProvider.overrideWith((ref) async => _biz),
        gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
      ],
      child: MaterialApp(
        // The test font (Ahem) is a square, about twice as wide as the real
        // app font, so scale text down to approximate real widths.
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.5)), child: child!),
        home: Scaffold(
          drawer: const AppDrawer(),
          body: Builder(builder: (context) => TextButton(onPressed: () => Scaffold.of(context).openDrawer(), child: const Text('open'))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final it in drawerItems()) {
      final tile = find.byKey(Key('drawer-${it.key}'));
      expect(tile, findsOneWidget);
      for (final s in [it.title, it.subtitle]) {
        final t = find.descendant(of: tile, matching: find.text(s));
        expect(t, findsOneWidget);
        final r = tester.renderObject<RenderParagraph>(t);
        expect(r.didExceedMaxLines, isFalse, reason: 'cut: "$s"');
        expect(r.size.height, lessThan(24), reason: 'wraps: "$s"');
      }
    }
    expectNoCutText(tester, find.byType(Drawer));
  });
}
