import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/widgets/kit/fill_section.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../../core/theme/palettes.dart';
import '../activity/activity_screen.dart';
import '../profile/user_avatar.dart';
import '../templates/reply_templates.dart';
import 'theme_picker.dart';
import '../notifications/push_prompt.dart';
import '../notifications/push_service.dart';
import '../reports/report_screen.dart';
import '../auth/auth_repository.dart';
import '../business/business_repository.dart';
import '../business/business.dart';
import '../google_profile/profile_repository.dart';
import '../google_reviews/reply_settings_sheet.dart';
import '../onboarding/options.dart';
import 'account_logic.dart';
import 'account_sections.dart';
import 'business_settings_sheet.dart';
import 'subscription_provider.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  static final _privacyUrl = Uri.parse('https://vistrow.com/privacy-policy');
  static final _termsUrl = Uri.parse('https://vistrow.com/terms');
  static final _supportEmail = Uri.parse('mailto:hello@vistrow.com?subject=RevYne%20help');

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently deletes your RevYne account, your business, review page visits and private messages, '
              'and removes RevYne\'s access to your Google profile.',
            ),
            SizedBox(height: 10),
            Text(deleteGoogleNote),
            SizedBox(height: 10),
            Text('This cannot be undone.'),
          ],
        ),
        actions: [
          // Cancel is the default choice: focused and the primary-styled button.
          FilledButton(autofocus: true, onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(supabaseProvider).functions.invoke('account-delete');
      await ref.read(authRepositoryProvider).signOut();
    } on FunctionException catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete your account. Please try again.')));
      }
    }
  }

  static String _toneLabel(String v) => [for (final (id, label, _) in replyToneOptions) if (id == v) label].firstOrNull ?? v;
  static String _langLabel(String c) => [for (final (id, label) in reviewLanguageOptions) if (id == c) label].firstOrNull ?? c;

  /// Accordions with "x/y filled" counters, counted from real data only.
  Widget _preferences(
    BuildContext context,
    WidgetRef ref,
    Business? business,
    Widget Function(IconData, String, {String? value, VoidCallback? onTap, Color? color}) row,
    Widget Function(List<Widget>) group,
  ) {
    final review = business == null
        ? null
        : reviewPageItems(
            products: business.products,
            reviewLanguages: business.reviewLanguages,
            replyTone: business.replyTone,
            toneLabel: _toneLabel,
            langLabel: _langLabel,
          );
    Widget editButton(String label, VoidCallback? onPressed) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: onPressed, icon: const Icon(Icons.edit_outlined, size: 18), label: Text(label)),
        );
    final profile = ref.watch(gbpProfileProvider);
    Widget google() {
      if (profile.hasValue) {
        final p = profile.requireValue.profile;
        final items = googleItems(description: p.description, phone: p.phone, website: p.website, hoursCount: p.hours.length, primaryCategory: p.primaryCategory);
        return FillSection(
          icon: Icons.storefront_outlined,
          title: 'Google profile basics',
          description: 'What customers see first on Google',
          done: filledCount(items),
          total: items.length,
          child: Column(children: [
            FillRows(items: items),
            editButton('Edit on the Google profile page', () => context.go(Routes.google)),
          ]),
        );
      }
      return AppCard(
        child: Text(
          profile.hasError ? "Couldn't load your Google profile." : 'Loading your Google profile…',
          style: const TextStyle(color: AppColors.muted, fontSize: 14),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (review != null)
          FillSection(
            icon: Icons.qr_code_2_rounded,
            title: 'Review page',
            description: 'Products, languages and reply tone',
            done: filledCount(review),
            total: review.length,
            child: Column(children: [
              FillRows(items: review),
              editButton('Edit products, tone & languages', () => BusinessSettingsSheet.show(context, business!)),
            ]),
          ),
        if (business != null && business.isVerified) ...[const SizedBox(height: AppSpacing.md), google()],
        const SizedBox(height: AppSpacing.md),
        group([row(Icons.auto_awesome_rounded, 'AI reply length & language', value: 'By rating', onTap: () => ReplySettingsSheet.show(context, ref))]),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(supabaseProvider).auth.currentUser;
    final business = ref.watch(myBusinessProvider).value;
    final name = user?.userMetadata?['full_name'] as String?;
    final planAsync = ref.watch(subscriptionProvider);

    Widget row(IconData icon, String label, {String? value, VoidCallback? onTap, Color? color}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(icon, color: color ?? AppColors.violet, size: 22),
                const SizedBox(width: 14),
                Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: color ?? AppColors.ink))),
                if (value != null) Text(value, style: const TextStyle(color: AppColors.muted)),
                if (onTap != null) ...[const SizedBox(width: 6), const Icon(Icons.chevron_right_rounded, color: AppColors.outline)],
              ],
            ),
          ),
        );

    Widget group(List<Widget> rows) => AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                rows[i],
                if (i != rows.length - 1) const Divider(indent: 54),
              ],
            ],
          ),
        );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
          children: [
            Text('Account', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              child: Row(
                children: [
                  // Tap to change: own photo, or back to the Google one.
                  GestureDetector(
                    onTap: () => changeProfilePhoto(context, ref),
                    child: Stack(clipBehavior: Clip.none, children: [
                      const UserAvatar(size: 60),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.violet,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(Icons.photo_camera_rounded, size: 13, color: Colors.white),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name ?? 'Your account', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                        Text(user?.email ?? '', style: const TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 6),
                        // The real plan; nothing while loading or after a failed load.
                        if (planAsync.hasValue)
                          StatusPill(label: planView(planAsync.requireValue, DateTime.now()).name, background: AppColors.violet50, foreground: AppColors.violet700),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Business'),
            const SizedBox(height: AppSpacing.sm),
            group([
              row(Icons.storefront_outlined, business?.name ?? 'Your business', value: business?.city),
              row(
                Icons.description_outlined,
                'Monthly reports',
                onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const ReportScreen())),
              ),
              row(
                Icons.bookmarks_outlined,
                'Reply templates',
                onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const ReplyTemplatesScreen())),
              ),
              row(
                Icons.palette_outlined,
                'App colour',
                value: BrandPalette.current.name,
                onTap: () => showThemePicker(context),
              ),
              row(
                Icons.history_rounded,
                'Activity log',
                onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const ActivityScreen())),
              ),
              if (PushService.available)
                row(
                  Icons.notifications_outlined,
                  'Review alerts',
                  value: switch (ref.watch(pushStatusProvider).value) {
                    AuthorizationStatus.authorized => 'On',
                    null => null,
                    _ => 'Off',
                  },
                  onTap: ref.watch(pushStatusProvider).value == AuthorizationStatus.authorized ? null : () => turnOnAlerts(context, ref),
                ),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Preferences'),
            const SizedBox(height: AppSpacing.sm),
            _preferences(context, ref, business, row, group),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Plan & billing'),
            const SizedBox(height: AppSpacing.sm),
            planAsync.when(
              data: (sub) => PlanCard(view: planView(sub, DateTime.now())),
              loading: () => const PlanPlaceholder(),
              error: (_, _) => PlanPlaceholder(onRetry: () => ref.invalidate(subscriptionProvider)),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Help & legal'),
            const SizedBox(height: AppSpacing.sm),
            group([
              row(Icons.support_agent_rounded, 'Contact support', onTap: () => launchUrl(_supportEmail)),
              row(Icons.privacy_tip_outlined, 'Privacy policy', onTap: () => launchUrl(_privacyUrl, mode: LaunchMode.externalApplication)),
              row(Icons.description_outlined, 'Terms of service', onTap: () => launchUrl(_termsUrl, mode: LaunchMode.externalApplication)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const DeleteInfo(),
            const SizedBox(height: AppSpacing.md),
            group([
              row(Icons.logout_rounded, 'Sign out', onTap: () => ref.read(authRepositoryProvider).signOut()),
              row(Icons.delete_outline_rounded, 'Delete account', color: AppColors.danger, onTap: () => _confirmDelete(context, ref)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const Center(child: BrandMark(size: 22)),
            const SizedBox(height: 6),
            const Center(child: Text('Made by Vistrow Technologies', style: TextStyle(color: AppColors.muted, fontSize: 12.5))),
          ],
        ),
      ),
    );
  }
}
