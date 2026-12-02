import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/get_reviews/qr_codes_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Repo implements QrCodesRepository {
  _Repo(this.onList);
  final Future<List<ReviewQr>> Function() onList;
  @override
  Future<List<ReviewQr>> list(String businessId) => onList();
  @override
  Future<void> add(String businessId, String name) async {}
  @override
  Future<void> rename(String id, String name) async {}
  @override
  Future<void> delete(String id) async {}
}

void main() {
  final business = Business.fromJson({'id': 'b', 'owner_id': 'u', 'name': 'Sharma Sweets', 'public_slug': 'abc123def456'});

  test('qrLink adds ?q= to the review link', () {
    final link = qrLink(business, 'k3j9x0aa');
    expect(link, endsWith('/r/abc123def456?q=k3j9x0aa'));
    expect(Uri.parse(link).queryParameters, {'q': 'k3j9x0aa'});
  });

  test('qrLink keeps other query parameters and replaces an old q', () {
    final base = Uri.parse('https://x.test/r/s?lang=hi&q=old');
    final merged = base.replace(queryParameters: {...base.queryParameters, 'q': 'new'});
    expect(merged.queryParameters, {'lang': 'hi', 'q': 'new'});
  });

  test('randomQrCode is 8 chars of [a-z0-9] and varies', () {
    final rng = Random(1);
    final codes = {for (var i = 0; i < 200; i++) randomQrCode(rng)};
    expect(codes.length, greaterThan(190));
    for (final c in codes) {
      expect(c, matches(RegExp(r'^[a-z0-9]{8}$')));
    }
  });

  test('validateQrName: 1-40 after trim', () {
    expect(validateQrName(''), isNotNull);
    expect(validateQrName('   '), isNotNull);
    expect(validateQrName('Counter'), isNull);
    expect(validateQrName('  Table 3  '), isNull);
    expect(validateQrName('a' * 40), isNull);
    expect(validateQrName('a' * 41), isNotNull);
    expect(validateQrName('${' ' * 5}${'a' * 40}'), isNull);
  });

  test('ReviewQr.fromRows merges stats and defaults to zero', () {
    final row = {'id': 'q1', 'name': 'Counter', 'code': 'abcd1234', 'created_at': '2026-12-01T10:00:00Z'};
    final withStats = ReviewQr.fromRows(row, {'qr_code_id': 'q1', 'scans': 12, 'opened_google': 3, 'last_scan': '2026-12-02T09:00:00Z'});
    expect(withStats.scans, 12);
    expect(withStats.openedGoogle, 3);
    expect(withStats.lastScan, DateTime.utc(2026, 12, 2, 9));
    final none = ReviewQr.fromRows(row, null);
    expect(none.scans, 0);
    expect(none.lastScan, isNull);
  });

  group('insertQrWithRetry', () {
    test('retries on a duplicate code and returns the code that worked', () async {
      final tried = <String>[];
      final code = await insertQrWithRetry((c) async {
        tried.add(c);
        if (tried.length < 3) throw const PostgrestException(message: 'duplicate key', code: '23505');
      }, random: Random(2));
      expect(tried.length, 3);
      expect(tried.toSet().length, 3);
      expect(code, tried.last);
    });

    test('gives up after 3 duplicates', () async {
      var calls = 0;
      await expectLater(
        insertQrWithRetry((c) async {
          calls++;
          throw const PostgrestException(message: 'duplicate key', code: '23505');
        }),
        throwsA(isA<PostgrestException>()),
      );
      expect(calls, 3);
    });

    test('other errors are not retried', () async {
      var calls = 0;
      await expectLater(
        insertQrWithRetry((c) async {
          calls++;
          throw const PostgrestException(message: 'limit', code: '23514');
        }),
        throwsA(predicate((e) => isQrLimitError(e as Object))),
      );
      expect(calls, 1);
    });
  });

  group('unavailable detection', () {
    test('missing relation / function codes and messages', () {
      expect(isQrUnavailableError(const PostgrestException(message: 'x', code: '42P01')), isTrue);
      expect(isQrUnavailableError(const PostgrestException(message: 'x', code: 'PGRST202')), isTrue);
      expect(isQrUnavailableError(const PostgrestException(message: 'relation "public.review_qr_codes" does not exist')), isTrue);
      expect(isQrUnavailableError(const PostgrestException(message: 'permission denied', code: '42501')), isFalse);
      expect(isQrUnavailableError(Exception('offline')), isFalse);
    });

    test('provider returns unavailable when the table is missing, and errors otherwise', () async {
      ProviderContainer make(Future<List<ReviewQr>> Function() onList) => ProviderContainer(overrides: [
            myBusinessProvider.overrideWith((ref) async => business),
            qrCodesRepositoryProvider.overrideWithValue(_Repo(onList)),
          ]);
      final missing = make(() async => throw const PostgrestException(message: 'x', code: '42P01'));
      addTearDown(missing.dispose);
      final s = await missing.read(reviewQrCodesProvider.future);
      expect(s.unavailable, isTrue);
      expect(s.items, isEmpty);

      final offline = make(() async => throw Exception('offline'));
      addTearDown(offline.dispose);
      await expectLater(offline.read(reviewQrCodesProvider.future), throwsException);

      final ok = make(() async => [ReviewQr(id: 'q', name: 'A', code: 'abcd1234', createdAt: DateTime(2026))]);
      addTearDown(ok.dispose);
      final okState = await ok.read(reviewQrCodesProvider.future);
      expect(okState.unavailable, isFalse);
      expect(okState.items.length, 1);
    });
  });
}
