import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// SAFETY: account-delete is a fake that records the call and throws. Nothing real is reached.
final log = <String>[];

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Functions extends Fake implements FunctionsClient {
  _Functions(this.error);
  final Object error;
  @override
  noSuchMethod(Invocation invocation) {
    log.add('invoke');
    throw error;
  }
}

class _Client extends Fake implements SupabaseClient {
  _Client(this.error);
  final Object error;
  @override
  GoTrueClient get auth => _Auth();
  @override
  FunctionsClient get functions => _Functions(error);
}

class _AuthRepo extends Fake implements AuthRepository {
  @override
  Future<void> signOut() async => log.add('signOut');
}

Future<void> startDelete(WidgetTester tester, Object error) async {
  log.clear();
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      supabaseProvider.overrideWithValue(_Client(error)),
      authRepositoryProvider.overrideWithValue(_AuthRepo()),
      myPhotoUrlProvider.overrideWith((ref) async => null),
      myBusinessProvider.overrideWith((ref) async => null),
      subscriptionProvider.overrideWith((ref) async => null),
    ],
    child: const MaterialApp(home: AccountScreen()),
  ));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Delete account'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete account'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a failed delete shows the error snackbar and does not sign out', (tester) async {
    await startDelete(tester, Exception('boom'));
    expect(find.text('Delete your account?'), findsOneWidget);
    expect(log, isEmpty); // nothing happens before the owner confirms
    await tester.tap(find.widgetWithText(TextButton, 'Delete forever'));
    await tester.pumpAndSettle();
    expect(log, ['invoke']);
    expect(find.text('Could not delete the account. Please try again.'), findsOneWidget);
    expect(find.text('Delete your account?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a FunctionException also shows a retry message and does not sign out', (tester) async {
    await startDelete(tester, const FunctionException(status: 500));
    await tester.tap(find.widgetWithText(TextButton, 'Delete forever'));
    await tester.pumpAndSettle();
    expect(log, ['invoke']);
    expect(find.text('Could not delete your account. Please try again.'), findsOneWidget);
  });

  testWidgets('Cancel (the default) calls nothing', (tester) async {
    await startDelete(tester, Exception('boom'));
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(log, isEmpty);
    expect(find.text('Delete your account?'), findsNothing);
    expect(find.textContaining('Could not delete'), findsNothing);
  });
}
