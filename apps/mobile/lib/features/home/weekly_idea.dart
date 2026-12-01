// "This week's idea": one AI-drafted post idea per week (edge function
// gbp-suggestions). It is only ever a draft; nothing is posted from here.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';
import '../business/business_repository.dart';

class WeeklyIdeaException implements Exception {
  const WeeklyIdeaException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Suggestion {
  const Suggestion({
    required this.id,
    required this.topic,
    required this.summary,
    this.weekStart = '',
    this.kind = 'evergreen',
    this.festival,
    this.imageHint = '',
    this.status = 'new',
  });

  final String id;
  final String weekStart;
  final String topic;
  final String kind; // 'evergreen' or festival-linked
  final String? festival;
  final String summary;
  final String imageHint;
  final String status; // 'new' | 'dismissed' | 'used'

  bool get isFestival => kind != 'evergreen';

  /// "Festival · Diwali", or just "Festival" when no name came back.
  String get festivalLabel => (festival ?? '').trim().isEmpty ? 'Festival' : 'Festival · ${festival!.trim()}';

  factory Suggestion.fromJson(Map<String, dynamic> json) => Suggestion(
        id: json['id']?.toString() ?? '',
        weekStart: json['weekStart']?.toString() ?? '',
        topic: json['topic']?.toString() ?? '',
        kind: json['kind']?.toString() ?? 'evergreen',
        festival: json['festival']?.toString(),
        summary: json['summary']?.toString() ?? '',
        imageHint: json['imageHint']?.toString() ?? '',
        status: json['status']?.toString() ?? 'new',
      );

  /// Same rule as the web app: only a 'new' idea is shown.
  static Suggestion? shownOnly(Suggestion? s) => s != null && s.status == 'new' ? s : null;
}

class WeeklyIdeaRepository {
  WeeklyIdeaRepository(this._client);

  final SupabaseClient _client;

  /// Returns the response; a 'limit' status comes back as-is (not thrown).
  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    Map<String, dynamic> data;
    try {
      final res = await _client.functions.invoke('gbp-suggestions', body: body);
      data = Map<String, dynamic>.from(res.data as Map);
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map && details['error'] is String ? details['error'] as String : null;
      throw WeeklyIdeaException(message ?? 'Could not reach Google right now. Please try again.');
    }
    switch (data['status']) {
      case 'ok':
      case 'limit':
        return data;
      case 'not_linked':
        throw const WeeklyIdeaException('Link your Google Business Profile first.');
      case 'reconnect':
        throw const WeeklyIdeaException('Google access expired. Please connect your Google profile again.');
      case 'api_not_approved':
        throw const WeeklyIdeaException('Google has not switched on this feature for RevYne yet.');
      default:
        throw WeeklyIdeaException(data['message'] as String? ?? 'Something went wrong. Please try again.');
    }
  }

  Suggestion? _parse(Map<String, dynamic> data) {
    final raw = data['suggestion'];
    return raw is Map ? Suggestion.shownOnly(Suggestion.fromJson(Map<String, dynamic>.from(raw))) : null;
  }

  /// This week's idea, or null when none / dismissed / used.
  Future<Suggestion?> current() async {
    final data = await _call({'action': 'current'});
    if (data['status'] == 'limit') {
      throw WeeklyIdeaException(data['message'] as String? ?? 'No suggestion available right now. Please check back tomorrow.');
    }
    return _parse(data);
  }

  /// A fresh idea; [limit] holds the message when this week's allowance is used up.
  Future<({Suggestion? suggestion, String? limit})> another(String id) async {
    final data = await _call({'action': 'another', 'id': id});
    if (data['status'] == 'limit') {
      return (suggestion: null, limit: data['message'] as String? ?? "You have used this week's ideas. A new one arrives next week.");
    }
    return (suggestion: _parse(data), limit: null);
  }

  Future<void> dismiss(String id) => _call({'action': 'dismiss', 'id': id});

  Future<void> markUsed(String id) => _call({'action': 'used', 'id': id});
}

final weeklyIdeaRepositoryProvider = Provider<WeeklyIdeaRepository>((ref) => WeeklyIdeaRepository(ref.watch(supabaseProvider)));

/// This week's idea; null when the business isn't verified or there is no new idea.
/// No automatic retry (Riverpod 3): the owner sees the reason and taps Retry.
final weeklyIdeaProvider = FutureProvider<Suggestion?>(retry: (_, _) => null, (ref) async {
  final business = await ref.watch(myBusinessProvider.future);
  if (business == null || !business.isVerified) return null;
  return ref.watch(weeklyIdeaRepositoryProvider).current();
});
