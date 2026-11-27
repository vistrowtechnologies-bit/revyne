import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/get_reviews/review_requests_list.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';

void main() {
  // Obviously fake numbers only.
  group('reviewRequestInsertRow', () {
    test('has exactly the four allowed columns', () {
      final row = reviewRequestInsertRow(businessId: 'b1', phone: '919000000001', country: 'IN', name: 'Test Customer');
      expect(row.keys.toSet(), {'business_id', 'customer_name', 'phone', 'country'});
      expect(row['business_id'], 'b1');
      expect(row['customer_name'], 'Test Customer');
      expect(row['phone'], '919000000001');
      expect(row['country'], 'IN');
    });

    test('blank or missing name becomes null', () {
      expect(reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'IN', name: '   ')['customer_name'], isNull);
      expect(reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'IN')['customer_name'], isNull);
    });

    test('name is trimmed and cut to 80 characters like the web', () {
      final row = reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'IN', name: '  ${'a' * 100}  ');
      expect(row['customer_name'], 'a' * 80);
      final emoji = reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'IN', name: '😀' * 90);
      expect((emoji['customer_name'] as String).runes.length, 80);
    });

    test('phone is digits only', () {
      final row = reviewRequestInsertRow(businessId: 'b', phone: '+91 90000-00001', country: 'IN');
      expect(row['phone'], '919000000001');
    });

    test('rejects bad phone or country without echoing them', () {
      for (final bad in ['1234567', '1' * 16, 'abc']) {
        expect(
          () => reviewRequestInsertRow(businessId: 'b', phone: bad, country: 'IN'),
          throwsA(isA<ArgumentError>().having((e) => e.toString(), 'message', isNot(contains(bad)))),
        );
      }
      expect(() => reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'in'), throwsArgumentError);
      expect(() => reviewRequestInsertRow(businessId: 'b', phone: '919000000001', country: 'IND'), throwsArgumentError);
    });
  });

  test('ReviewRequest.fromJson reads the selected columns', () {
    final r = ReviewRequest.fromJson({
      'id': 'r1',
      'customer_name': null,
      'phone': '919000000001',
      'country': 'IN',
      'created_at': '2026-11-27T10:00:00Z',
    });
    expect(r.name, isNull);
    expect(r.phone, '919000000001');
    expect(r.createdAt.isUtc, isTrue);
  });

  test('list limit is 50', () => expect(reviewRequestListLimit, 50));

  group('formatRequestPhone', () {
    test('known country: +dial national', () {
      expect(formatRequestPhone('919000000001', 'IN'), '+91 9000000001');
      expect(formatRequestPhone('971500000001', 'AE'), '+971 500000001');
    });
    test('unknown country or mismatched dial code: +digits', () {
      expect(formatRequestPhone('919000000001', 'ZZ'), '+919000000001');
      expect(formatRequestPhone('449000000001', 'IN'), '+449000000001');
    });
  });
}
