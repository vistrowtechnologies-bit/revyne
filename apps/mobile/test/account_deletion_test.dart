import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/deletion/delete_flow_screen.dart';
import 'package:revyne_app/features/account/deletion/deletion_export.dart';
import 'package:revyne_app/features/account/deletion/deletion_repository.dart';
import 'package:revyne_app/features/account/deletion/deletion_state.dart';
import 'package:revyne_app/features/account/deletion/pending_deletion_screen.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// SAFETY: only fakes. The real account-delete function is never reached.
class FakeRepo implements AccountDeletionRepository {
  final log = <String>[];
  Object? requestError;
  AccountDeletionState current = AccountDeletionPending(
    requestedAt: DateTime(2026, 12, 3),
    scheduledFor: DateTime(2027, 1, 2, 12),
    daysLeft: 30,
  );
  @override
  Future<AccountDeletionState> status() async => current;
  @override
  Future<AccountDeletionState> request({required String confirm, String? reason}) async {
    log.add('request:$confirm:${reason ?? '-'}');
    if (requestError != null) throw requestError!;
    return current;
  }

  @override
  Future<void> restore() async {
    log.add('restore');
    current = const AccountDeletionActive();
  }

  @override
  Future<String> export() async => '{}';
}

class FakeAuth extends Fake implements AuthRepository {
  final log = <String>[];
  @override
  Future<void> signOut() async => log.add('signOut');
}

const biz = Business(id: 'b', ownerId: 'u', name: 'Acme Grills', publicSlug: 'a');

Future<void> pumpApp(WidgetTester t, Widget home, FakeRepo repo, {FakeAuth? auth}) async {
  t.view.physicalSize = const Size(420, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      accountDeletionV2Provider.overrideWithValue(true),
      accountDeletionRepositoryProvider.overrideWithValue(repo),
      accountDeletionStateProvider.overrideWith((ref) => repo.status()),
      myBusinessProvider.overrideWith((ref) async => biz),
      authRepositoryProvider.overrideWithValue(auth ?? FakeAuth()),
      exportSharerProvider.overrideWithValue((_, _) async {}),
    ],
    child: MaterialApp(home: home),
  ));
  await t.pumpAndSettle();
}

void main() {
  test('typed confirm: business name (trim, case-insensitive) or DELETE', () {
    expect(deletionConfirmMatches('  acme grills ', 'Acme Grills'), isTrue);
    expect(deletionConfirmMatches('DELETE', 'Acme Grills'), isTrue);
    expect(deletionConfirmMatches(' delete ', null), isTrue);
    expect(deletionConfirmMatches('Acme', 'Acme Grills'), isFalse);
    expect(deletionConfirmMatches('', ''), isFalse);
    expect(deletionConfirmMatches('   ', '   '), isFalse);
  });

  test('error bodies map to typed exceptions', () {
    expect(mapDeletionError(400, {'error': 'confirm_mismatch', 'message': 'no'}), isA<ConfirmMismatchException>());
    final p = mapDeletionError(409, {'error': 'already_pending', 'scheduledFor': '2027-01-02T00:00:00Z'});
    expect((p as AlreadyPendingException).scheduledFor, isNotNull);
    expect(mapDeletionError(400, {'error': 'not_pending'}), isA<NotPendingException>());
    expect(mapDeletionError(410, {'error': 'grace_expired'}), isA<GraceExpiredException>());
    expect(mapDeletionError(403, {'error': 'account_pending_deletion'}), isA<AccountPendingException>());
    expect(mapDeletionError(500, 'x'), isA<AccountDeletionFailure>());
  });

  test('repository always sends an action and maps FunctionException', () async {
    final bodies = <Map<String, dynamic>>[];
    final repo = SupabaseAccountDeletionRepository((b) async {
      bodies.add(b);
      if (b['action'] == 'restore') throw const FunctionException(status: 410, details: {'error': 'grace_expired'});
      if (b['action'] == 'status') return {'state': 'pending_deletion', 'requestedAt': '2026-12-03T00:00:00Z', 'scheduledFor': '2027-01-02T00:00:00Z', 'daysLeft': 30};
      return {'state': 'active'};
    });
    expect(await repo.status(), isA<AccountDeletionPending>());
    await expectLater(repo.restore(), throwsA(isA<GraceExpiredException>()));
    await repo.request(confirm: 'DELETE', reason: 'privacy');
    expect(bodies.every((b) => b['action'] != null), isTrue);
    expect(bodies.last, {'action': 'request', 'confirm': 'DELETE', 'reason': 'privacy'});
  });

  test('profile columns map to a state', () {
    expect(AccountDeletionState.fromProfile(), isA<AccountDeletionActive>());
    final s = AccountDeletionState.fromProfile(requestedAt: '2026-12-03T00:00:00Z', scheduledFor: '2027-01-02T00:00:00Z', now: DateTime.utc(2026, 12, 3));
    expect((s as AccountDeletionPending).daysLeft, 30);
  });

  testWidgets('flow: button disabled until a match, then requests and shows the date', (t) async {
    final repo = FakeRepo();
    await pumpApp(t, const DeleteAccountFlowScreen(), repo);
    expect(find.textContaining('does not cancel a Google Play subscription'), findsOneWidget);
    await t.tap(find.text('Privacy concerns'));
    await t.tap(find.text('Continue to delete'));
    await t.pumpAndSettle();
    FilledButton btn() => t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Delete my account'));
    expect(btn().onPressed, isNull);
    await t.enterText(find.byType(TextField), 'acme');
    await t.pump();
    expect(btn().onPressed, isNull);
    await t.enterText(find.byType(TextField), ' ACME grills ');
    await t.pump();
    expect(btn().onPressed, isNotNull);
    await t.tap(find.widgetWithText(FilledButton, 'Delete my account'));
    await t.pumpAndSettle();
    expect(repo.log, ['request:ACME grills:privacy']);
    expect(find.textContaining('2 Jan 2027'), findsOneWidget);
  });

  testWidgets('flow: confirm_mismatch from the server shows its message', (t) async {
    final repo = FakeRepo()..requestError = const ConfirmMismatchException('Nope, try again');
    await pumpApp(t, const DeleteAccountFlowScreen(), repo);
    await t.tap(find.text('Continue to delete'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'delete');
    await t.pump();
    await t.tap(find.widgetWithText(FilledButton, 'Delete my account'));
    await t.pumpAndSettle();
    expect(find.text('Nope, try again'), findsOneWidget);
  });

  testWidgets('gate shows the date and days left; Restore calls restore; Sign out signs out', (t) async {
    final repo = FakeRepo();
    final auth = FakeAuth();
    await pumpApp(t, const PendingDeletionScreen(), repo, auth: auth);
    expect(find.textContaining('2 Jan 2027'), findsOneWidget);
    expect(find.textContaining('30 days left'), findsOneWidget);
    await t.tap(find.text('Restore my account'));
    await t.pumpAndSettle();
    expect(repo.log, ['restore']);
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    expect(auth.log, ['signOut']);
  });

  test('flag off: the state provider is active and never calls the repository', () async {
    final repo = FakeRepo();
    final c = ProviderContainer(overrides: [
      accountDeletionV2Provider.overrideWithValue(false),
      accountDeletionRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(c.dispose);
    expect(await c.read(accountDeletionStateProvider.future), isA<AccountDeletionActive>());
    expect(repo.log, isEmpty);
  });
}
