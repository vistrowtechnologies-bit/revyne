import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/account_logic.dart';

// Mirrors the cases of apps/web-preview/src/lib/account.ts, plus the row parser.
final now = DateTime(2026, 11, 27, 10);
final future = DateTime(2026, 12, 27);
final past = DateTime(2026, 3, 9);

Subscription sub(SubStatus s, {String plan = 'pro', DateTime? end, String? provider = 'google_play'}) =>
    Subscription(plan: plan, status: s, periodEnd: end, provider: provider);

void main() {
  group('planView', () {
    test('no row is the free plan', () {
      final v = planView(null, now);
      expect(v.name, 'Free plan');
      expect(v.pill, 'Free');
      expect(v.tone, PlanTone.neutral);
      expect(v.lines, ['No payment method is on file and nothing is charged.', "Paid plans aren't available yet."]);
      expect(v.manageUrl, isNull);
    });

    test('plan id free is the free plan even with a status', () {
      final v = planView(sub(SubStatus.active, plan: 'free', end: future), now);
      expect(v.name, 'Free plan');
      expect(v.pill, 'Free');
      expect(v.manageUrl, isNull);
    });

    test('plan name is the id in title case', () {
      expect(planView(sub(SubStatus.active), now).name, 'Pro plan');
      expect(planView(sub(SubStatus.active, plan: 'pro_plus'), now).name, 'Pro Plus plan');
      expect(planView(sub(SubStatus.active, plan: 'growth-yearly'), now).name, 'Growth Yearly plan');
    });

    test('active shows the next billing date and the Google Play line', () {
      final v = planView(sub(SubStatus.active, end: future), now);
      expect(v.pill, 'Active');
      expect(v.tone, PlanTone.ok);
      expect(v.lines, ['Next billing date: 27 Dec 2026.', 'Manage or cancel it in Google Play.']);
      expect(v.manageUrl, 'https://play.google.com/store/account/subscriptions');
    });

    test('active without an end date', () {
      expect(planView(sub(SubStatus.active), now).lines.first, 'Your plan is active.');
    });

    test('other provider: contact support, no link', () {
      final v = planView(sub(SubStatus.active, end: future, provider: 'razorpay'), now);
      expect(v.lines, ['Next billing date: 27 Dec 2026.', 'To cancel, contact support.']);
      expect(v.manageUrl, isNull);
      expect(planView(sub(SubStatus.active, end: future, provider: null), now).lines.last, 'To cancel, contact support.');
    });

    test('pending is amber Confirming', () {
      final v = planView(sub(SubStatus.pending), now);
      expect(v.pill, 'Confirming');
      expect(v.tone, PlanTone.warn);
      expect(v.lines, ['Your payment is being confirmed. This usually takes a few minutes.']);
      expect(v.manageUrl, isNotNull);
      expect(planView(sub(SubStatus.pending, provider: 'razorpay'), now).manageUrl, isNull);
    });

    test('past_due is red Payment failed', () {
      final v = planView(sub(SubStatus.pastDue, end: future), now);
      expect(v.pill, 'Payment failed');
      expect(v.tone, PlanTone.bad);
      expect(v.lines, ['The last payment did not go through. Update your payment method to keep your plan.', 'Manage or cancel it in Google Play.']);
    });

    test('cancelled with the end date ahead is amber and says until when', () {
      final v = planView(sub(SubStatus.cancelled, end: future), now);
      expect(v.pill, 'Cancelled');
      expect(v.tone, PlanTone.warn);
      expect(v.lines, ['Cancelled. You keep your plan until 27 Dec 2026.']);
    });

    test('cancelled with the end date passed (or none) is grey', () {
      for (final end in [past, null]) {
        final v = planView(sub(SubStatus.cancelled, end: end), now);
        expect(v.tone, PlanTone.neutral);
        expect(v.lines, ['This plan was cancelled.']);
      }
    });

    test('cancelled exactly now counts as passed', () {
      expect(planView(sub(SubStatus.cancelled, end: now), now).tone, PlanTone.neutral);
    });

    test('expired is grey Ended with its date, and has no manage link', () {
      final v = planView(sub(SubStatus.expired, end: past), now);
      expect(v.pill, 'Ended');
      expect(v.tone, PlanTone.neutral);
      expect(v.lines, ['Ended on 9 Mar 2026.']);
      expect(v.manageUrl, isNull);
      expect(planView(sub(SubStatus.expired), now).lines, ['This plan has ended.']);
    });

    test('no prices or refund terms in any view', () {
      final all = <String>[];
      for (final s in SubStatus.values) {
        for (final p in ['google_play', 'razorpay', null]) {
          final v = planView(sub(s, end: future, provider: p), now);
          all..add(v.name)..add(v.pill)..addAll(v.lines);
        }
      }
      final text = all.join(' ').toLowerCase();
      expect(text, isNot(contains('₹')));
      expect(text, isNot(contains('rs.')));
      expect(text, isNot(contains('\$')));
      expect(text, isNot(contains('refund')));
      expect(RegExp(r'\d+\s*(/|per)\s*(month|year)').hasMatch(text), isFalse);
    });
  });

  test('dateLabel is day, short month, year', () {
    expect(dateLabel(DateTime(2026, 12, 27)), '27 Dec 2026');
    expect(dateLabel(DateTime(2027, 1, 5)), '5 Jan 2027');
    expect(dateLabel(DateTime(2026, 9, 1)), '1 Sep 2026');
  });

  group('Subscription.fromRow', () {
    test('parses a row', () {
      final s = Subscription.fromRow({'plan': 'pro', 'status': 'past_due', 'current_period_end': '2026-12-27T00:00:00Z', 'provider': 'google_play'});
      expect(s.status, SubStatus.pastDue);
      expect(s.plan, 'pro');
      expect(s.provider, 'google_play');
      expect(s.periodEnd, isNotNull);
    });

    test('null end date and provider', () {
      final s = Subscription.fromRow({'plan': 'pro', 'status': 'active', 'current_period_end': null, 'provider': null});
      expect(s.periodEnd, isNull);
      expect(s.provider, isNull);
    });

    test('an unknown status throws instead of guessing a plan', () {
      expect(() => Subscription.fromRow({'plan': 'pro', 'status': 'weird'}), throwsFormatException);
    });
  });

  group('fill counters', () {
    String tone(String v) => v.toUpperCase();
    String lang(String c) => c;

    test('review page: 3 of 3 when everything is set', () {
      final items = reviewPageItems(products: ['Haircut'], reviewLanguages: ['en', 'hi'], replyTone: 'friendly', toneLabel: tone, langLabel: lang);
      expect(filledCount(items), 3);
      expect(items.map((i) => i.value), ['Haircut', 'en, hi', 'FRIENDLY']);
    });

    test('review page: nothing set is 0 of 3', () {
      final items = reviewPageItems(products: [], reviewLanguages: [], replyTone: '', toneLabel: tone, langLabel: lang);
      expect(filledCount(items), 0);
      expect(items.length, 3);
      expect(items.last.value, '');
    });

    test('review page: counts each item on its own', () {
      expect(filledCount(reviewPageItems(products: ['x'], reviewLanguages: [], replyTone: '', toneLabel: tone, langLabel: lang)), 1);
      expect(filledCount(reviewPageItems(products: [], reviewLanguages: ['en'], replyTone: 'warm', toneLabel: tone, langLabel: lang)), 2);
    });

    test('google basics: all five filled', () {
      final items = googleItems(description: 'We fix things', phone: '+91 98765 43210', website: 'https://x.in', hoursCount: 5, primaryCategory: 'Salon');
      expect(filledCount(items), 5);
      expect(items.length, 5);
    });

    test('google basics: blanks and whitespace do not count', () {
      final items = googleItems(description: '   ', phone: '', website: ' ', hoursCount: 0);
      expect(filledCount(items), 0);
      expect(items.map((i) => i.key), ['description', 'phone', 'website', 'hours', 'category']);
    });

    test('google basics: empty category string does not count, hours show Set', () {
      final items = googleItems(description: 'd', phone: 'p', website: 'w', hoursCount: 3, primaryCategory: '');
      expect(filledCount(items), 4);
      expect(items[3].value, 'Set');
    });
  });
}
