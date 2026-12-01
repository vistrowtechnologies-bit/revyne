import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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

/// "Plan & billing" card for a loaded plan. No prices or refund terms anywhere.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.view});

  final PlanView view;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = planToneColors(view.tone);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.stars_rounded, color: AppColors.violet, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Text(view.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section))),
              StatusPill(label: view.pill, background: bg, foreground: fg),
            ],
          ),
          const SizedBox(height: 10),
          for (final l in view.lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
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
class PlanPlaceholder extends StatelessWidget {
  const PlanPlaceholder({super.key, this.onRetry});

  /// Null while loading; set after an error.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: onRetry == null
          ? const Text('Loading your plan…', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))
          : Row(
              children: [
                const Expanded(child: Text("Couldn't load your plan.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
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
class FillRows extends StatelessWidget {
  const FillRows({super.key, required this.items});

  final List<FillItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final i in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: Text(i.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body, color: AppColors.ink))),
                const SizedBox(width: 12),
                Expanded(
                  flex: 5,
                  child: Text(
                    i.filled ? i.value : 'Not added yet',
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
