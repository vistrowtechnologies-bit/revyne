import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/supabase/supabase_providers.dart';
import '../business/business.dart';
import '../business/business_repository.dart';

// Several named QR codes per business, each with its own scan count (A13).
// Mirrors backend/supabase/migrations/20261201000000_review_qr_codes.sql.
// That migration may not be applied yet: every call can fail with "relation does
// not exist", which the provider turns into the quiet `unavailable` state.

/// Most QR codes a business can have (DB trigger enforces the same).
const maxQrCodes = 20;

/// Longest QR name the table accepts.
const qrNameMax = 40;

/// One QR code with its stats. [scans] = visits that came through this QR.
class ReviewQr {
  const ReviewQr({
    required this.id,
    required this.name,
    required this.code,
    required this.createdAt,
    this.scans = 0,
    this.openedGoogle = 0,
    this.lastScan,
  });

  final String id;
  final String name;
  final String code;
  final DateTime createdAt;
  final int scans;
  final int openedGoogle;
  final DateTime? lastScan;

  ReviewQr copyWith({String? name, int? scans, int? openedGoogle, DateTime? lastScan}) => ReviewQr(
        id: id,
        name: name ?? this.name,
        code: code,
        createdAt: createdAt,
        scans: scans ?? this.scans,
        openedGoogle: openedGoogle ?? this.openedGoogle,
        lastScan: lastScan ?? this.lastScan,
      );

  /// [stats] is the matching row of `review_qr_stats`, or null (no scans yet).
  factory ReviewQr.fromRows(Map<String, dynamic> row, Map<String, dynamic>? stats) => ReviewQr(
        id: row['id'] as String,
        name: row['name'] as String,
        code: row['code'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
        scans: (stats?['scans'] as num?)?.toInt() ?? 0,
        openedGoogle: (stats?['opened_google'] as num?)?.toInt() ?? 0,
        lastScan: stats?['last_scan'] == null ? null : DateTime.parse(stats!['last_scan'] as String),
      );
}

/// The review link for one QR: the plain review link plus `?q=<code>`.
/// Keeps any query the plain link already has.
String qrLink(Business business, String code) {
  final base = Uri.parse(Env.reviewLink(business.publicSlug));
  final query = {...base.queryParameters, 'q': code};
  return base.replace(queryParameters: query).toString();
}

const _codeChars = 'abcdefghijklmnopqrstuvwxyz0123456789';

/// 8 random lowercase letters and digits (the table accepts 6-12).
String randomQrCode(Random random) => String.fromCharCodes(
      List.generate(8, (_) => _codeChars.codeUnitAt(random.nextInt(_codeChars.length))),
    );

/// Null when [input] is a usable name (1-40 characters after trimming), else a short message.
String? validateQrName(String input) {
  final n = input.trim().runes.length;
  if (n == 0) return 'Give this QR a name.';
  if (n > qrNameMax) return 'Keep the name to $qrNameMax characters.';
  return null;
}

/// True when the table or function is missing (migration not applied yet).
bool isQrUnavailableError(Object error) {
  if (error is! PostgrestException) return false;
  const codes = {'42P01', '42883', 'PGRST202', 'PGRST205'};
  if (codes.contains(error.code)) return true;
  final text = '${error.message} ${error.details ?? ''}'.toLowerCase();
  return text.contains('does not exist') || text.contains('schema cache');
}

bool _isDuplicate(Object error) => error is PostgrestException && error.code == '23505';

/// True when the 20-per-business limit trigger fired.
bool isQrLimitError(Object error) => error is PostgrestException && error.code == '23514';

/// Calls [insert] with a fresh random code; on a unique-code clash tries again, up to [attempts] times.
Future<String> insertQrWithRetry(
  Future<void> Function(String code) insert, {
  Random? random,
  int attempts = 3,
}) async {
  final rng = random ?? Random.secure();
  Object? last;
  for (var i = 0; i < attempts; i++) {
    final code = randomQrCode(rng);
    try {
      await insert(code);
      return code;
    } catch (e) {
      if (!_isDuplicate(e)) rethrow;
      last = e;
    }
  }
  throw last!;
}

/// What the screens need. A seam so tests can use a fake.
abstract class QrCodesRepository {
  /// Oldest first, with scan stats merged in.
  Future<List<ReviewQr>> list(String businessId);

  Future<void> add(String businessId, String name);

  Future<void> rename(String id, String name);

  Future<void> delete(String id);
}

class SupabaseQrCodesRepository implements QrCodesRepository {
  SupabaseQrCodesRepository(this._client, {this.random});

  final SupabaseClient _client;
  final Random? random;

  @override
  Future<List<ReviewQr>> list(String businessId) async {
    final rows = await _client
        .from('review_qr_codes')
        .select('id,name,code,created_at')
        .eq('business_id', businessId)
        .order('created_at', ascending: true);
    final stats = await _client.rpc('review_qr_stats', params: {'p_business': businessId});
    final byId = <String, Map<String, dynamic>>{
      if (stats is List)
        for (final s in stats)
          if (s is Map) (s['qr_code_id'] as String): Map<String, dynamic>.from(s),
    };
    return [for (final r in rows) ReviewQr.fromRows(r, byId[r['id']])];
  }

  @override
  Future<void> add(String businessId, String name) async {
    final clean = name.trim();
    final error = validateQrName(clean);
    if (error != null) throw ArgumentError(error);
    await insertQrWithRetry(
      (code) => _client.from('review_qr_codes').insert({'business_id': businessId, 'name': clean, 'code': code}),
      random: random,
    );
  }

  @override
  Future<void> rename(String id, String name) async {
    final clean = name.trim();
    final error = validateQrName(clean);
    if (error != null) throw ArgumentError(error);
    await _client.from('review_qr_codes').update({'name': clean}).eq('id', id);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('review_qr_codes').delete().eq('id', id);
  }
}

final qrCodesRepositoryProvider = Provider<QrCodesRepository>((ref) => SupabaseQrCodesRepository(ref.watch(supabaseProvider)));

/// The list, or [unavailable] true with an empty list when the database does not have QR codes yet.
class QrCodesState {
  const QrCodesState({this.items = const [], this.unavailable = false});

  final List<ReviewQr> items;
  final bool unavailable;

  bool get atLimit => items.length >= maxQrCodes;
}

/// Other errors (offline, signed out) stay errors; only a missing table or function becomes `unavailable`.
final reviewQrCodesProvider = FutureProvider<QrCodesState>(retry: (_, _) => null, (ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null) return const QrCodesState();
  try {
    return QrCodesState(items: await ref.watch(qrCodesRepositoryProvider).list(business.id));
  } catch (e) {
    if (isQrUnavailableError(e)) return const QrCodesState(unavailable: true);
    rethrow;
  }
});
