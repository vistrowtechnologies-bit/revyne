import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import 'account_logic.dart';

/// Reads the owner's own subscriptions row (RLS returns only their row). The
/// app never writes it; only the billing backend does. Null means no row.
class SubscriptionRepository {
  SubscriptionRepository(this._client);
  final SupabaseClient _client;

  Future<Subscription?> mine() async {
    final row = await _client.from('subscriptions').select('plan,status,current_period_end,provider').maybeSingle();
    return row == null ? null : Subscription.fromRow(row);
  }
}

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) => SubscriptionRepository(ref.watch(supabaseProvider)));

/// No automatic retry: a failure shows "Couldn't load your plan." with Try again.
final subscriptionProvider = FutureProvider<Subscription?>(retry: (_, _) => null, (ref) {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(subscriptionRepositoryProvider).mine();
});
