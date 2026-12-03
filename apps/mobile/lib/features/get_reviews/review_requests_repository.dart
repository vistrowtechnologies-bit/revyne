import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../business/business_repository.dart';

// Log of review requests the owner opened in WhatsApp (build order step 4).
// A row records that WhatsApp was opened, not that a message was delivered.
// Personal data: owner-only RLS, deleted after 90 days, never cached on disk,
// and never printed or logged. Mirrors apps/web-preview/src/lib/api.ts.

/// Longest customer name the table accepts.
const reviewRequestNameMax = 80;

/// Most rows the list loads.
const reviewRequestListLimit = 50;

/// One logged request. [phone] is digits only, with the dial code.
class ReviewRequest {
  const ReviewRequest({
    required this.id,
    required this.phone,
    required this.country,
    required this.createdAt,
    this.name,
  });

  final String id;
  final String? name;
  final String phone;
  final String country;
  final DateTime createdAt;

  factory ReviewRequest.fromJson(Map<String, dynamic> json) => ReviewRequest(
        id: json['id'] as String,
        name: json['customer_name'] as String?,
        phone: json['phone'] as String,
        country: json['country'] as String,
        createdAt: DateTime.parse(json['created_at'] as String),
      );
}

/// The row to insert: exactly the four columns the table grants.
/// A blank name becomes null; a longer name is trimmed to 80 characters (the web
/// does the same). Throws [ArgumentError] (without echoing the values) when the
/// phone is not 8-15 digits or the country is not two capital letters.
Map<String, Object?> reviewRequestInsertRow({
  required String businessId,
  required String phone,
  required String country,
  String? name,
}) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (!RegExp(r'^[0-9]{8,15}$').hasMatch(digits)) {
    throw ArgumentError('Phone must be 8-15 digits.');
  }
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(country)) {
    throw ArgumentError('Country must be two capital letters.');
  }
  final trimmed = (name ?? '').trim();
  final cut = String.fromCharCodes(trimmed.runes.take(reviewRequestNameMax)).trim();
  return {
    'business_id': businessId,
    'customer_name': cut.isEmpty ? null : cut,
    'phone': digits,
    'country': country,
  };
}

/// What the screens need. A seam so tests can use a fake.
abstract class ReviewRequestsRepository {
  /// Newest first, at most [reviewRequestListLimit].
  Future<List<ReviewRequest>> list(String businessId);

  Future<void> add({required String businessId, required String phone, required String country, String? name});

  /// Deletes the row from the database.
  Future<void> delete(String id);
}

class SupabaseReviewRequestsRepository implements ReviewRequestsRepository {
  SupabaseReviewRequestsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ReviewRequest>> list(String businessId) async {
    final rows = await _client
        .from('review_requests')
        .select('id,customer_name,phone,country,created_at')
        .eq('business_id', businessId)
        .order('created_at', ascending: false)
        .limit(reviewRequestListLimit);
    return rows.map(ReviewRequest.fromJson).toList();
  }

  @override
  Future<void> add({required String businessId, required String phone, required String country, String? name}) async {
    await _client
        .from('review_requests')
        .insert(reviewRequestInsertRow(businessId: businessId, phone: phone, country: country, name: name));
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('review_requests').delete().eq('id', id);
  }
}

final reviewRequestsRepositoryProvider =
    Provider<ReviewRequestsRepository>((ref) => SupabaseReviewRequestsRepository(ref.watch(supabaseProvider)));

/// The owner's latest requests. Errors (offline, table missing) surface as an
/// error state, never as an empty list.
final reviewRequestsProvider = FutureProvider<List<ReviewRequest>>(retry: (_, _) => null, (ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null) return const [];
  return ref.watch(reviewRequestsRepositoryProvider).list(business.id);
});
