import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'account_logic.dart';

/// Colours for a plan pill tone.
(Color, Color) planToneColors(PlanTone t) => switch (t) {
      PlanTone.ok => (AppColors.successSoft, AppColors.success),
      PlanTone.warn => (AppColors.warningSoft, AppColors.warningText),
      PlanTone.bad => (AppColors.dangerSoft, AppColors.danger),
      PlanTone.neutral => (AppColors.violet50, AppColors.violet700),
    };

/// Looks [key] up; keeps [fallback] (the English the screen already had) when the key has no text.
String trOr(WidgetRef ref, String key, String fallback) {
  final s = trWatch(ref, key);
  return s == key ? fallback : s;
}

final _dateTail = RegExp(r'^(Next billing date: |Cancelled\. You keep your plan until |Ended on )(.+)\.$');

/// Shows a plan name, pill or line from [planView] in the app language. The
/// English stays exactly as planView wrote it; text without a key is left as is.
String localPlanText(WidgetRef ref, String s) {
  const exact = {
    'Free plan': 'plan.free.name',
    'Free': 'plan.free.pill',
    'Active': 'plan.active.pill',
    'Confirming': 'plan.pending.pill',
    'Payment failed': 'plan.pastDue.pill',
    'Cancelled': 'plan.cancelled.pill',
    'Ended': 'plan.expired.pill',
    'No payment method is on file and nothing is charged.': 'plan.free.line',
    'Your plan is active.': 'plan.active.line',
    'Manage or cancel it in Google Play.': 'plan.manage.play',
    'To cancel, contact support.': 'plan.manage.support',
    'Your payment is being confirmed. This usually takes a few minutes.': 'plan.pending.line',
    'The last payment did not go through. Update your payment method to keep your plan.': 'plan.pastDue.line',
    'This plan was cancelled.': 'plan.cancelled.line',
    'This plan has ended.': 'plan.expired.line',
  };
  final k = exact[s];
  if (k != null) return trWatch(ref, k);
  final m = _dateTail.firstMatch(s);
  if (m != null) {
    final key = switch (m[1]!) {
      'Next billing date: ' => 'plan.active.next',
      'Ended on ' => 'plan.expired.on',
      _ => 'plan.cancelled.until',
    };
    return trWatch(ref, key, args: {'date': m[2]!});
  }
  if (s.endsWith(' plan')) return trWatch(ref, 'plan.name', args: {'name': s.substring(0, s.length - 5)});
  return s;
}

/// "Plan & billing" card for a loaded plan. No prices or refund terms anywhere.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key, required this.view});

  final PlanView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (bg, fg) = planToneColors(view.tone);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.stars_rounded, color: AppColors.violet, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Text(localPlanText(ref, view.name), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section))),
              StatusPill(label: localPlanText(ref, view.pill), background: bg, foreground: fg),
            ],
          ),
          const SizedBox(height: 10),
          for (final l in view.lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(localPlanText(ref, l), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
            ),
          if (view.manageUrl != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => launchUrl(Uri.parse(view.manageUrl!), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Manage in Google Play'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Plan card while loading or after a failed load. Never shows "Free plan" as if it were data.
class PlanPlaceholder extends ConsumerWidget {
  const PlanPlaceholder({super.key, this.onRetry});

  /// Null while loading; set after an error.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      child: onRetry == null
          ? Text(trWatch(ref, 'plan.loading'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body))
          : Row(
              children: [
                const Expanded(child: Text("Couldn't load your plan.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
                TextButton(onPressed: onRetry, child: Text(trWatch(ref, 'common.tryAgain'))),
              ],
            ),
    );
  }
}

const deleteIntro = 'Deleting your account removes:';
const deleteItems = [
  'your RevYne account and profile photo',
  'your business, review page and QR link (the QR stops working)',
  'review page visits and private messages',
  'review requests, scheduled posts, reply templates and notifications',
  'photos stored in RevYne',
  "RevYne's access to your Google profile",
];
const deleteGoogleNote = "Reviews, posts and photos already on Google stay on Google; RevYne can't remove them.";

/// What account deletion removes (matches the account-delete function and the table cascades).
class DeleteInfo extends StatelessWidget {
  const DeleteInfo({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(deleteIntro, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          const SizedBox(height: 6),
          for (final g in deleteItems)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                  Expanded(child: Text(g, style: const TextStyle(color: AppColors.ink, fontSize: AppFont.body))),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const Text(deleteGoogleNote, style: TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
        ],
      ),
    );
  }
}

/// Read-only label/value rows for a fill section. A missing value shows "Not added yet" in warning colours.
class FillRows extends ConsumerWidget {
  const FillRows({super.key, required this.items});

  final List<FillItem> items;

  static const _labelKeys = {
    'products': 'account.fill.products',
    'languages': 'account.fill.languages',
    'tone': 'account.replyTone',
    'description': 'account.fill.description',
    'phone': 'google.contact.phone',
    'website': 'google.contact.website',
    'hours': 'google.hours.title',
    'category': 'google.contact.category',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    String label(FillItem i) => trOr(ref, _labelKeys[i.key] ?? '', i.label);
    String value(FillItem i) => switch (i.key) {
          'hours' when i.value == 'Set' => trWatch(ref, 'account.fill.set'),
          'tone' when i.value.isNotEmpty => trOr(ref, 'account.tone.${i.value.toLowerCase()}', i.value),
          _ => i.value,
        };
    return Column(
      children: [
        for (final i in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: Text(label(i), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body, color: AppColors.ink))),
                const SizedBox(width: 12),
                Expanded(
                  flex: 5,
                  child: Text(
                    i.filled ? value(i) : trWatch(ref, 'kit.notAdded'),
                    textAlign: TextAlign.right,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppFont.body, color: i.filled ? AppColors.muted : AppColors.warningText, fontWeight: i.filled ? FontWeight.w400 : FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
