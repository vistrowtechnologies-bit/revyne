import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/supabase/supabase_providers.dart';
import 'deletion_state.dart';

/// Sends one JSON body to `account-delete` and returns the decoded 2xx body.
/// Non-2xx must throw a [FunctionException].
typedef DeletionInvoker = Future<Map<String, dynamic>> Function(Map<String, dynamic> body);

abstract class AccountDeletionRepository {
  Future<AccountDeletionState> status();
  Future<AccountDeletionState> request({required String confirm, String? reason});
  Future<void> restore();

  /// The export as pretty JSON text, ready to save or share.
  Future<String> export();
}

class SupabaseAccountDeletionRepository implements AccountDeletionRepository {
  SupabaseAccountDeletionRepository(this._invoke);
  final DeletionInvoker _invoke;

  /// Always sends an `action`; never calls the function with an empty body
  /// (the old deployed version would delete the account).
  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    try {
      return await _invoke(body);
    } on FunctionException catch (e) {
      throw mapDeletionError(e.status, e.details);
    } on AccountDeletionException {
      rethrow;
    } catch (_) {
      throw const AccountDeletionFailure();
    }
  }

  @override
  Future<AccountDeletionState> status() async {
    final r = await _call({'action': 'status'});
    try {
      return AccountDeletionState.fromJson(r);
    } on FormatException {
      throw const AccountDeletionFailure();
    }
  }

  @override
  Future<AccountDeletionState> request({required String confirm, String? reason}) async {
    final r = await _call({'action': 'request', 'confirm': confirm, 'reason': ?reason});
    try {
      return AccountDeletionState.fromJson(r);
    } on FormatException {
      throw const AccountDeletionFailure();
    }
  }

  @override
  Future<void> restore() async {
    await _call({'action': 'restore'});
  }

  @override
  Future<String> export() async {
    final r = await _call({'action': 'export'});
    return const JsonEncoder.withIndent('  ').convert(r);
  }
}

/// Maps the function's HTTP status + error body to a typed exception.
AccountDeletionException mapDeletionError(int status, Object? details) {
  final body = details is Map ? details : const {};
  final code = body['error'];
  final scheduled = DateTime.tryParse('${body['scheduledFor']}');
  if (status == 400 && code == 'confirm_mismatch') return ConfirmMismatchException(body['message'] as String?);
  if (status == 409 && code == 'already_pending') return AlreadyPendingException(scheduled);
  if (status == 400 && code == 'not_pending') return const NotPendingException();
  if (status == 410 && code == 'grace_expired') return const GraceExpiredException();
  if (status == 403 && code == 'account_pending_deletion') return AccountPendingException(scheduled);
  return AccountDeletionFailure(status);
}

/// Overridable so tests (and the flag-off default) never reach the real function.
final accountDeletionV2Provider = Provider<bool>((_) => Env.accountDeletionV2);

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>((ref) {
  final client = ref.watch(supabaseProvider);
  return SupabaseAccountDeletionRepository((body) async {
    final res = await client.functions.invoke('account-delete', body: body);
    final data = res.data;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  });
});

/// The deletion state. With the flag off it is always active and makes no call.
final accountDeletionStateProvider = FutureProvider<AccountDeletionState>(
  (ref) async {
    if (!ref.watch(accountDeletionV2Provider)) return const AccountDeletionActive();
    if (ref.watch(currentUserIdProvider) == null) return const AccountDeletionActive();
    return ref.watch(accountDeletionRepositoryProvider).status();
  },
  retry: (_, _) => null,
);

/// Hands the export JSON to the share sheet: (text, filename).
typedef ExportSharer = Future<void> Function(String json, String filename);
