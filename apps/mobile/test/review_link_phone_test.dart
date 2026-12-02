import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/get_reviews/phone.dart';
import 'package:revyne_app/features/get_reviews/review_link_card.dart';

void main() {
  final india = countryOf('IN');

  group('trunk 0', () {
    test('098765 43210 becomes 919876543210', () {
      expect(nationalDigits(india, '098765 43210'), '9876543210');
      expect(waNumber(india, '098765 43210'), '919876543210');
      expect(isValidNumber(india, '098765 43210'), isTrue);
    });
    test('only a single 0 is dropped', () {
      expect(nationalDigits(india, '0098765 4321'), '098765 4321'.replaceAll(' ', ''));
    });
    test('plain and +91 numbers unchanged', () {
      expect(waNumber(india, '9876543210'), '919876543210');
      expect(waNumber(india, '+91 98765 43210'), '919876543210');
    });
    test('UK number with trunk 0', () {
      expect(waNumber(countryOf('GB'), '07911 123456'), '447911123456');
    });
  });

  group('urls', () {
    test('whatsAppUri strips spaces and symbols from the number', () {
      final u = whatsAppUri('Hi there', '91 98765-43210');
      expect(u.toString(), startsWith('https://wa.me/919876543210?text='));
      expect(u.toString(), isNot(contains(' ')));
      expect(u.scheme, 'https');
    });
    test('empty number gives a recipient-less link', () {
      final u = whatsAppUri('Hi', '');
      expect(u.host, 'wa.me');
      expect(u.queryParameters['text'], 'Hi');
    });
    test('cleanReviewLink fixes spaces and double slashes', () {
      expect(cleanReviewLink(' https://revyne-pied.vercel.app//r//abc '), 'https://revyne-pied.vercel.app/r/abc');
      expect(cleanReviewLink('https://x.app/r/abc/'), 'https://x.app/r/abc');
      expect(cleanReviewLink('https://x.app/r/ab c'), 'https://x.app/r/abc');
    });
    test('cleaned link is valid https with no // after the host', () {
      final u = Uri.parse(cleanReviewLink('https://x.app//r/abc'));
      expect(u.scheme, 'https');
      expect(u.hasAuthority, isTrue);
      expect(u.path, isNot(contains('//')));
    });
  });
}
