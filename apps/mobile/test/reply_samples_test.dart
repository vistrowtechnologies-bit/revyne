import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/reply_samples.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';

String s(String? c, ReplyGroup g, {ReplyLength l = ReplyLength.long}) => categorySampleReply(category: c, group: g, businessName: 'Acme', length: l);

void main() {
  test('category rules', () {
    expect(sampleCategoryFor('Salon & Beauty'), SampleCategory.beauty);
    expect(sampleCategoryFor('Restaurant'), SampleCategory.food);
    expect(sampleCategoryFor('Cafe'), SampleCategory.food);
    expect(sampleCategoryFor('Clinic & Healthcare'), SampleCategory.health);
    expect(sampleCategoryFor('Retail Store'), SampleCategory.retail);
    expect(sampleCategoryFor('Jewellery'), SampleCategory.retail);
    expect(sampleCategoryFor('Real Estate'), SampleCategory.generic);
    expect(sampleCategoryFor('Professional Services'), SampleCategory.generic);
    expect(sampleCategoryFor(null), SampleCategory.generic);
  });

  test('1-2 stars differs from 3-5 stars and apologises', () {
    for (final c in ['Salon', 'Restaurant', 'Clinic', 'Shop', null]) {
      final hi = s(c, ReplyGroup.high);
      final lo = s(c, ReplyGroup.low);
      expect(hi, isNot(lo), reason: '$c');
      expect(lo.toLowerCase(), contains('sorry'), reason: '$c');
      expect(hi.toLowerCase(), contains('thank'), reason: '$c');
      expect(lo.toLowerCase(), isNot(contains('refund')));
      expect(lo.toLowerCase(), isNot(contains('free')));
    }
  });

  test('categories differ and the business name is inserted', () {
    final all = {for (final c in ['Salon', 'Restaurant', 'Clinic', 'Shop', null]) s(c, ReplyGroup.high)};
    expect(all.length, 5);
    for (final g in ReplyGroup.values) {
      for (final c in ['Salon', 'Restaurant', 'Clinic', 'Shop', null]) {
        expect(s(c, g), contains('Acme'));
        expect(s(c, g), isNot(contains('{name}')));
      }
    }
  });

  test('length picks 1 to 4 sentences, Automatic is 3', () {
    String t(ReplyLength l) => s('Cafe', ReplyGroup.high, l: l);
    expect(t(ReplyLength.short).length, greaterThan(t(ReplyLength.ultraShort).length));
    expect(t(ReplyLength.long).startsWith(t(ReplyLength.medium)), isTrue);
    expect(t(ReplyLength.auto), t(ReplyLength.medium));
    expect(t(ReplyLength.medium).startsWith(t(ReplyLength.short)), isTrue);
  });
}
