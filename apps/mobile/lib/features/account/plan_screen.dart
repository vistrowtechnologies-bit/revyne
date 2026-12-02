import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../shell/app_header.dart';
import 'account_logic.dart';
import 'account_sections.dart';
import 'subscription_provider.dart';

final cancelPlanUri = Uri.parse(playSubscriptionsUrl);

typedef PlanLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

/// "Cancel plan" is only for a paid plan that is still running.
bool canCancelPlan(Subscription? sub) => sub != null && sub.plan != 'free' && (sub.status == SubStatus.active || sub.status == SubStatus.pastDue);

class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key, this.launch});

  /// Injectable so tests never open a browser.
  final PlanLauncher? launch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(subscriptionProvider);
    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'nav.myPlan')), actions: const [MenuAction()]),
      body: ListView(
        padding: const EdgeInsets.all(AppSizes.screenMargin),
        children: [
          planAsync.when(
            data: (sub) => PlanCard(view: planView(sub, DateTime.now())),
            loading: () => const PlanPlaceholder(),
            error: (_, _) => PlanPlaceholder(onRetry: () => ref.invalidate(subscriptionProvider)),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: trWatch(ref, 'plan.billingHistory')),
          const SizedBox(height: AppSpacing.sm),
          // The app can only read the subscriptions row; there is no payments table to list.
          const AppCard(
            child: Row(
              children: [
                Icon(Icons.receipt_long_outlined, color: AppColors.muted, size: 22),
                SizedBox(width: 12),
                Expanded(child: Text('No payments yet.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
              ],
            ),
          ),
          if (canCancelPlan(planAsync.value)) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: EdgeInsets.zero,
              child: InkWell(
                key: const Key('cancel-plan'),
                onTap: () => (launch ?? (u, m) => launchUrl(u, mode: m))(cancelPlanUri, LaunchMode.externalApplication),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  child: Row(
                    children: [
                      Icon(Icons.cancel_outlined, color: AppColors.danger, size: 22),
                      SizedBox(width: 14),
                      Expanded(child: Text('Cancel plan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: AppColors.danger))),
                      Icon(Icons.open_in_new_rounded, color: AppColors.outline, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          const Center(child: Text('Plans and prices are coming soon.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
        ],
      ),
    );
  }
}
