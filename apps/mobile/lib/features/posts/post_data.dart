// Data for the Posts tab that has no home elsewhere yet: the list of ideas
// (this week's and past ones) and "Retry" for a failed scheduled post. Both
// call edge-function actions that may not be deployed yet, so each one has a
// quiet fallback and the tab works before and after the deploy.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../home/weekly_idea.dart';

/// Ideas with their status (new / used / dismissed), newest week first.
/// Asks gbp-suggestions {action:'list'}; on ANY error or unknown answer it falls
/// back to just this week's idea. No error is ever shown for that fallback.
final postIdeasProvider = FutureProvider<List<Suggestion>>(retry: (_, _) => null, (ref) async {
  try {
    final res = await ref.watch(supabaseProvider).functions.invoke('gbp-suggestions', body: {'action': 'list'});
    final data = res.data;
    if (data is Map && data['status'] == 'ok' && data['suggestions'] is List) {
      return [
        for (final raw in data['suggestions'] as List)
          if (raw is Map) Suggestion.fromJson(Map<String, dynamic>.from(raw)),      ];
    }
  } catch (_) {
    // Not deployed yet, or offline: use this week's idea below.
  }
  try {
    final s = await ref.watch(weeklyIdeaProvider.future);
    return [?s];
  } catch (_) {
    return const [];
  }
});

enum RetryOutcome { ok, invalid, fallback }

class RetryResult {
  const RetryResult(this.outcome, [this.message]);
  final RetryOutcome outcome;
  final String? message;
}

/// Asks gbp-content {action:'schedule_retry', id} to try a failed post again.
/// - ok: the server queued it again.
/// - invalid: the server said no; [RetryResult.message] says why.
/// - fallback: the action isn't there (not deployed): open the create flow instead.
Future<RetryResult> retryScheduledPost(SupabaseClient client, String id) async {
  const generic = 'Could not retry this post. Please try again.';
  try {
    final res = await client.functions.invoke('gbp-content', body: {'action': 'schedule_retry', 'id': id});
    final data = res.data;
    if (data is Map) {
      switch (data['status']) {
        case 'ok':
          return const RetryResult(RetryOutcome.ok);
        case 'invalid':
          return RetryResult(RetryOutcome.invalid, data['message'] as String? ?? generic);
        default:
          final msg = '${data['message'] ?? ''}'.toLowerCase();
          if (msg.contains('unknown')) return const RetryResult(RetryOutcome.fallback);
          return RetryResult(RetryOutcome.invalid, data['message'] as String? ?? generic);
      }
    }
    return const RetryResult(RetryOutcome.fallback);
  } on FunctionException catch (e) {
    final d = e.details;
    final msg = d is Map ? '${d['error'] ?? d['message'] ?? ''}' : '$d';
    if (e.status == 400 || e.status == 404 || msg.toLowerCase().contains('unknown')) {
      // An invalid status can also arrive as a 400 with a message: show it when it isn't about the action.
      if (!msg.toLowerCase().contains('unknown') && d is Map && msg.isNotEmpty && e.status == 400) {
        return RetryResult(RetryOutcome.invalid, msg);
      }
      return const RetryResult(RetryOutcome.fallback);
    }
    return RetryResult(RetryOutcome.invalid, d is Map && msg.isNotEmpty ? msg : generic);
  } catch (_) {
    return const RetryResult(RetryOutcome.invalid, generic);
  }
}
