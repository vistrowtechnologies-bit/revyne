// Account page logic (build order step 6). Pure, so it can be tested.
// Port of apps/web-preview/src/lib/account.ts.
// Plan: read from RevYne's own subscriptions table row (client read-only; written only by the
// billing backend). Nothing here invents prices or refund terms.
// Fill counters: what the owner has set, counted from real data only.

enum SubStatus { active, pending, pastDue, cancelled, expired }

enum PlanTone { ok, warn, bad, neutral }

class Subscription {
  const Subscription({required this.plan, required this.status, this.periodEnd, this.provider});

  final String plan;
  final SubStatus status;
  final DateTime? periodEnd;

  /// 'google_play', 'razorpay' or anything else the backend writes; null when unknown.
  final String? provider;

  /// Reads a `subscriptions` row. An unknown status throws, so the screen shows
  /// a load error instead of guessing a plan.
  factory Subscription.fromRow(Map<String, dynamic> row) {
    final status = switch (row['status']) {
      'active' => SubStatus.active,
      'pending' => SubStatus.pending,
      'past_due' => SubStatus.pastDue,
      'cancelled' => SubStatus.cancelled,
      'expired' => SubStatus.expired,
      final other => throw FormatException('Unknown subscription status: $other'),
    };
    final end = row['current_period_end'];
    return Subscription(
      plan: row['plan'] as String,
      status: status,
      periodEnd: end is String ? DateTime.parse(end).toLocal() : null,
      provider: row['provider'] as String?,
    );
  }
}

class PlanView {
  const PlanView({required this.name, required this.pill, required this.tone, required this.lines, this.manageUrl});

  final String name;
  final String pill;
  final PlanTone tone;
  final List<String> lines;
  final String? manageUrl;
}

const playSubscriptionsUrl = 'https://play.google.com/store/account/subscriptions';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "27 Dec 2026" (day, short month, year), like en-IN on the web.
String dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "pro_plus" -> "Pro Plus".
String titleCase(String s) => s
    .replaceAll(RegExp(r'[_-]+'), ' ')
    .replaceAllMapped(RegExp(r'\b\w'), (m) => m[0]!.toUpperCase());

PlanView planView(Subscription? sub, DateTime now) {
  if (sub == null || sub.plan == 'free') {
    return const PlanView(
      name: 'Free plan',
      pill: 'Free',
      tone: PlanTone.neutral,
      lines: ["No payment method is on file and nothing is charged.", "Paid plans aren't available yet."],
    );
  }
  final name = '${titleCase(sub.plan)} plan';
  final end = sub.periodEnd;
  final play = sub.provider == 'google_play';
  final manageUrl = play ? playSubscriptionsUrl : null;
  final manage = play ? 'Manage or cancel it in Google Play.' : 'To cancel, contact support.';
  switch (sub.status) {
    case SubStatus.active:
      return PlanView(
        name: name,
        pill: 'Active',
        tone: PlanTone.ok,
        lines: [end != null ? 'Next billing date: ${dateLabel(end)}.' : 'Your plan is active.', manage],
        manageUrl: manageUrl,
      );
    case SubStatus.pending:
      return PlanView(
        name: name,
        pill: 'Confirming',
        tone: PlanTone.warn,
        lines: const ['Your payment is being confirmed. This usually takes a few minutes.'],
        manageUrl: manageUrl,
      );
    case SubStatus.pastDue:
      return PlanView(
        name: name,
        pill: 'Payment failed',
        tone: PlanTone.bad,
        lines: ['The last payment did not go through. Update your payment method to keep your plan.', manage],
        manageUrl: manageUrl,
      );
    case SubStatus.cancelled:
      return end != null && end.isAfter(now)
          ? PlanView(name: name, pill: 'Cancelled', tone: PlanTone.warn, lines: ['Cancelled. You keep your plan until ${dateLabel(end)}.'], manageUrl: manageUrl)
          : PlanView(name: name, pill: 'Cancelled', tone: PlanTone.neutral, lines: const ['This plan was cancelled.'], manageUrl: manageUrl);
    case SubStatus.expired:
      return PlanView(
        name: name,
        pill: 'Ended',
        tone: PlanTone.neutral,
        lines: [end != null ? 'Ended on ${dateLabel(end)}.' : 'This plan has ended.'],
      );
  }
}

class FillItem {
  const FillItem({required this.key, required this.label, required this.value, required this.filled});
  final String key;
  final String label;
  final String value;
  final bool filled;
}

int filledCount(List<FillItem> items) => items.where((i) => i.filled).length;

/// Review page: products, review languages, reply tone.
List<FillItem> reviewPageItems({
  required List<String> products,
  required List<String> reviewLanguages,
  required String replyTone,
  required String Function(String) toneLabel,
  required String Function(String) langLabel,
}) =>
    [
      FillItem(key: 'products', label: 'Products or services', value: products.join(', '), filled: products.isNotEmpty),
      FillItem(key: 'languages', label: 'Review languages', value: reviewLanguages.map(langLabel).join(', '), filled: reviewLanguages.isNotEmpty),
      FillItem(key: 'tone', label: 'Reply tone', value: replyTone.isNotEmpty ? toneLabel(replyTone) : '', filled: replyTone.isNotEmpty),
    ];

/// Google profile basics: the fields Google shows first and RevYne can edit.
List<FillItem> googleItems({
  required String description,
  required String phone,
  required String website,
  required int hoursCount,
  String? primaryCategory,
}) =>
    [
      FillItem(key: 'description', label: 'Description', value: description, filled: description.trim().isNotEmpty),
      FillItem(key: 'phone', label: 'Phone', value: phone, filled: phone.trim().isNotEmpty),
      FillItem(key: 'website', label: 'Website', value: website, filled: website.trim().isNotEmpty),
      FillItem(key: 'hours', label: 'Opening hours', value: hoursCount > 0 ? 'Set' : '', filled: hoursCount > 0),
      FillItem(key: 'category', label: 'Category', value: primaryCategory ?? '', filled: primaryCategory != null && primaryCategory.isNotEmpty),
    ];
