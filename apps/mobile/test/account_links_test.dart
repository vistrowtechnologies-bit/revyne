import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

// SAFETY: no network, no real launch, no delete. The launcher is a fake; the client fake throws on functions.
class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
  @override
  FunctionsClient get functions => throw StateError('account-delete must never be reached in a test');
}

class _Launcher extends Fake with MockPlatformInterfaceMixin implements UrlLauncherPlatform {
  _Launcher(this.result);
  final Object result; // bool to return, or an Object to throw
  final launched = <String>[];
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    if (result is bool) return result as bool;
    throw result;
  }
}

Future<void> pumpAccount(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      supabaseProvider.overrideWithValue(_Client()),
      myPhotoUrlProvider.overrideWith((ref) async => null),
      myBusinessProvider.overrideWith((ref) async => null),
      subscriptionProvider.overrideWith((ref) async => null),
    ],
    child: const MaterialApp(home: AccountScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  final original = UrlLauncherPlatform.instance;
  tearDown(() => UrlLauncherPlatform.instance = original);

  for (final (label, url) in [('Privacy policy', 'https://vistrow.com/privacy-policy'), ('Terms of service', 'https://vistrow.com/terms')]) {
    testWidgets('$label: a thrown launch error shows the snackbar, no exception', (tester) async {
      final fake = _Launcher(Exception('no browser'));
      UrlLauncherPlatform.instance = fake;
      await pumpAccount(tester);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(fake.launched, [url]);
      expect(find.text('Could not open the link.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$label: launch returning false shows the snackbar', (tester) async {
      UrlLauncherPlatform.instance = _Launcher(false);
      await pumpAccount(tester);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Could not open the link.'), findsOneWidget);
    });

    testWidgets('$label: a successful launch shows no snackbar', (tester) async {
      UrlLauncherPlatform.instance = _Launcher(true);
      await pumpAccount(tester);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Could not open the link.'), findsNothing);
    });
  }
}
