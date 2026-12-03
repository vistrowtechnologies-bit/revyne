/// Account-deletion state as the `account-delete` function reports it.
sealed class AccountDeletionState {
  const AccountDeletionState();

  /// Parses `{state:'active'}` or `{state:'pending_deletion', requestedAt, scheduledFor, daysLeft}`.
  factory AccountDeletionState.fromJson(Map<String, dynamic> json) {
    if (json['state'] == 'pending_deletion') {
      final scheduled = DateTime.tryParse('${json['scheduledFor']}');
      if (scheduled == null) throw const FormatException('scheduledFor missing');
      return AccountDeletionPending(
        requestedAt: DateTime.tryParse('${json['requestedAt']}') ?? DateTime.now(),
        scheduledFor: scheduled,
        daysLeft: (json['daysLeft'] as num?)?.toInt() ?? 0,
      );
    }
    return const AccountDeletionActive();
  }

  /// From profiles.deletion_requested_at / deletion_scheduled_for (null when active).
  factory AccountDeletionState.fromProfile({String? requestedAt, String? scheduledFor, DateTime? now}) {
    final scheduled = scheduledFor == null ? null : DateTime.tryParse(scheduledFor);
    if (scheduled == null) return const AccountDeletionActive();
    final left = scheduled.difference(now ?? DateTime.now()).inHours;
    return AccountDeletionPending(
      requestedAt: (requestedAt == null ? null : DateTime.tryParse(requestedAt)) ?? DateTime.now(),
      scheduledFor: scheduled,
      daysLeft: left <= 0 ? 0 : (left / 24).ceil(),
    );
  }
}

class AccountDeletionActive extends AccountDeletionState {
  const AccountDeletionActive();
}

class AccountDeletionPending extends AccountDeletionState {
  const AccountDeletionPending({required this.requestedAt, required this.scheduledFor, required this.daysLeft});
  final DateTime requestedAt;
  final DateTime scheduledFor;
  final int daysLeft;
}

/// Typed failures mapped from the function's error bodies.
sealed class AccountDeletionException implements Exception {
  const AccountDeletionException();
}

/// 400 confirm_mismatch
class ConfirmMismatchException extends AccountDeletionException {
  const ConfirmMismatchException([this.message]);
  final String? message;
}

/// 409 already_pending
class AlreadyPendingException extends AccountDeletionException {
  const AlreadyPendingException([this.scheduledFor]);
  final DateTime? scheduledFor;
}

/// 400 not_pending
class NotPendingException extends AccountDeletionException {
  const NotPendingException();
}

/// 410 grace_expired
class GraceExpiredException extends AccountDeletionException {
  const GraceExpiredException();
}

/// 403 account_pending_deletion (any other owner function)
class AccountPendingException extends AccountDeletionException {
  const AccountPendingException([this.scheduledFor]);
  final DateTime? scheduledFor;
}

/// Anything else (network, 5xx, bad body).
class AccountDeletionFailure extends AccountDeletionException {
  const AccountDeletionFailure([this.status]);
  final int? status;
}

const deletionReasons = <String, String>{
  'not_useful': 'Not useful for me',
  'too_expensive': 'Too expensive',
  'switching': 'Switching to another tool',
  'closing_business': 'Closing my business',
  'privacy': 'Privacy concerns',
  'other': 'Something else',
};

/// The typed confirmation: the business name (trim, case-insensitive) or DELETE.
bool deletionConfirmMatches(String input, String? businessName) {
  final t = input.trim().toLowerCase();
  if (t.isEmpty) return false;
  if (t == 'delete') return true;
  final n = businessName?.trim().toLowerCase() ?? '';
  return n.isNotEmpty && t == n;
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "12 Jan 2027" in the device's local time.
String formatDeletionDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}
