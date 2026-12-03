import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../google_reviews/reply_settings.dart';
import 'business.dart';

class BusinessRepository {
  BusinessRepository(this._client);

  final SupabaseClient _client;

  /// The owner's first business, or null if they haven't onboarded.
  /// Network/database errors are thrown, never turned into "no business" —
  /// otherwise an offline user would be sent back through onboarding.
  Future<Business?> fetchMine() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    final row = await _client
        .from('businesses')
        .select()
        .eq('owner_id', userId)
        .order('created_at')
        .limit(1)
        .maybeSingle();
    return row == null ? null : Business.fromJson(row);
  }

  /// Updates the RevYne-only preferences — the only columns owners may edit
  /// directly (businesses are created by gbp-connect).
  Future<Business> updatePreferences(String id, {required List<String> products, required List<String> reviewLanguages, required String replyTone}) async {
    final row = await _client
        .from('businesses')
        .update({'products': products, 'review_languages': reviewLanguages, 'reply_tone': replyTone})
        .eq('id', id)
        .select()
        .single();
    return Business.fromJson(row);
  }
}

/// Saves the per-rating reply settings (owners update their own row directly,
/// like [BusinessRepository.updatePreferences]). Only non-default values are
/// stored. An extension, so test fakes that implement [BusinessRepository] keep compiling.
extension ReplySettingsRepository on BusinessRepository {
  Future<void> updateReplySettings(String id, ReplySettings settings) async {
    await _client.from('businesses').update({'reply_settings': settings.toJson()}).eq('id', id);
  }
}

/// Saves the account-synced settings. Each PATCHes only its own column and
/// throws if the write fails (including "column does not exist" before the
/// migration is applied). Callers that treat the account as a bonus catch it.
extension AccountSettingsRepository on BusinessRepository {
  Future<void> updateWeeklyTargets(String businessId, Map<String, int> targets) async {
    try {
      await _client.from('businesses').update({'weekly_targets': targets}).eq('id', businessId);
    } catch (e) {
      throw Exception('Could not save weekly targets to the account: $e');
    }
  }

  Future<void> updatePostingTime(String businessId, String postingTime) async {
    if (!Business.postingTimeValues.contains(postingTime)) {
      throw ArgumentError.value(postingTime, 'postingTime', 'must be none, morning, afternoon or evening');
    }
    try {
      await _client.from('businesses').update({'posting_time': postingTime}).eq('id', businessId);
    } catch (e) {
      throw Exception('Could not save posting time to the account: $e');
    }
  }

  Future<void> updateFestivalReligions(String businessId, List<String> religions) async {
    final clean = <String>[];
    for (final r in religions) {
      if (!Business.festivalReligionValues.contains(r)) {
        throw ArgumentError.value(r, 'religions', 'must be one of ${Business.festivalReligionValues.join(', ')}');
      }
      if (!clean.contains(r)) clean.add(r);
    }
    try {
      await _client.from('businesses').update({'festival_religions': clean}).eq('id', businessId);
    } catch (e) {
      throw Exception('Could not save festival religions to the account: $e');
    }
  }
}

/// What the weekly targets and posting time need from the account. One seam so
/// tests can fake it. [mine] reads the business row fresh (select('*'), so the
/// new columns simply appear once the migration is applied and are absent
/// before it); the writes throw on failure.
class AccountSettingsGateway {
  const AccountSettingsGateway(this._repo);

  final BusinessRepository _repo;

  Future<Business?> mine() => _repo.fetchMine();
  Future<void> setWeeklyTargets(String businessId, Map<String, int> targets) => _repo.updateWeeklyTargets(businessId, targets);
  Future<void> setPostingTime(String businessId, String postingTime) => _repo.updatePostingTime(businessId, postingTime);
  Future<void> setFestivalReligions(String businessId, List<String> religions) => _repo.updateFestivalReligions(businessId, religions);
}

final accountSettingsGatewayProvider = Provider<AccountSettingsGateway>((ref) => AccountSettingsGateway(ref.read(businessRepositoryProvider)));

final businessRepositoryProvider = Provider<BusinessRepository>((ref) => BusinessRepository(ref.watch(supabaseProvider)));

/// Server-side truth for "has this user onboarded?". Refetches when the user changes.
final myBusinessProvider = FutureProvider<Business?>((ref) async {
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  return ref.watch(businessRepositoryProvider).fetchMine();
});
