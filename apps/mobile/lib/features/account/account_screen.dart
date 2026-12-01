import 'package:firebase_messaging/firebase_messaging.dart';
import '../shell/app_header.dart' show MenuAction;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/supabase/supabase_providers.dart';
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
import '../google_profile/profile_repository.dart';
import 'account_logic.dart';
import 'account_sections.dart';
import 'help_screen.dart';
import 'plan_screen.dart';
import 'posting_time.dart';
import 'preferences_screen.dart';
import 'subscription_provider.dart';

/// Section names the Account route accepts as `?section=`.
const accountSectionPlan = 'plan';
const accountSectionPreferences = 'preferences';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key, this.section});

  /// Optional section to scroll to the top of the page ('plan' or
  /// 'preferences'). Unknown or null leaves the page at the top.
  final String? section;

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _planKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scheduleScroll();
    _maybeOpenPreferences();
  }

  @override
  void didUpdateWidget(AccountScreen old) {
    super.didUpdateWidget(old);
    if (old.section != widget.section) {
      _scheduleScroll();
      _maybeOpenPreferences();
    }
  }

  /// section=preferences opens the Preferences page (inside the tab).
  void _maybeOpenPreferences() {
    if (widget.section != accountSectionPreferences) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PreferencesScreen()));
    });
  }

  GlobalKey? get _targetKey => switch (widget.section) {
        accountSectionPlan => _planKey,
        _ => null,
      };

  // Content above the target (business, Google profile, plan) loads after the
  // first frame and moves it. For a few seconds, until the owner scrolls by
  // hand, keep the section pinned to the top when the page size changes.
  DateTime? _pinUntil;
  bool _userScrolled = false;

  void _scheduleScroll() {
    if (_targetKey == null) {
      _pinUntil = null;
      return;
    }
    _userScrolled = false;
    _pinUntil = DateTime.now().add(const Duration(seconds: 4));
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget(animate: true));
  }

  void _scrollToTarget({required bool animate}) {
    final ctx = _targetKey?.currentContext;
    if (!mounted || ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0,
      duration: animate ? const Duration(milliseconds: 300) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  bool _onSizeChanged(SizeChangedLayoutNotification _) {
    final until = _pinUntil;
    if (until != null && !_userScrolled && DateTime.now().isBefore(until)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToTarget(animate: false));
    }
    return false;
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) _userScrolled = true;
    return false;
  }

  static final _privacyUrl = Uri.parse('https://vistrow.com/privacy-policy');
  static final _termsUrl = Uri.parse('https://vistrow.com/terms');
  static final _supportEmail = Uri.parse('mailto:hello@vistrow.com?subject=RevYne%20help');

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Sign out of RevYne?'),
            content: const Text('Your business and reviews stay safe. You can sign back in any time.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
            ],
          ),
        ) ??
        false;
    if (ok) await ref.read(authRepositoryProvider).signOut();
  }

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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseProvider).auth.currentUser;
    final business = ref.watch(myBusinessProvider).value;
    final name = user?.userMetadata?['full_name'] as String?;
    final planAsync = ref.watch(subscriptionProvider);
    // Counted from real data; unknown while the Google profile is still loading.
    final gbp = business != null && business.isVerified ? ref.watch(gbpProfileProvider) : null;
    final (prefsDone, prefsTotal) = preferencesProgress(
      business: business,
      google: gbp?.value?.profile,
      slot: ref.watch(postingTimeSlotProvider),
    );
    final String? prefsValue = business == null || (gbp != null && !gbp.hasValue) ? null : '$prefsDone of $prefsTotal filled';

    Widget row(IconData icon, String label, {String? value, VoidCallback? onTap, Color? color}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Icon(icon, color: color ?? AppColors.violet, size: 22),
                const SizedBox(width: 14),
                Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: color ?? AppColors.ink))),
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
      appBar: AppBar(title: const Text('Account'), actions: const [MenuAction()]),
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: _onSizeChanged,
          child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md,
              // A requested section needs room below it to reach the top of the page.
              widget.section == accountSectionPlan ? MediaQuery.sizeOf(context).height * 0.8 : 120),
          child: SizeChangedLayoutNotifier(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                        Text(name ?? 'Your account', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
                        // One line, never broken inside the address.
                        Text(
                          user?.email ?? '',
                          key: const Key('account-email'),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.muted),
                        ),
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
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReportScreen())),
              ),
              row(
                Icons.bookmarks_outlined,
                'Reply templates',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReplyTemplatesScreen())),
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
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ActivityScreen())),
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
            group([
              row(
                Icons.tune_rounded,
                'Preferences',
                value: prefsValue,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PreferencesScreen())),
              ),
            ]),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(key: _planKey, title: 'Plan & billing'),
            const SizedBox(height: AppSpacing.sm),
            planAsync.when(
              data: (sub) => PlanCard(view: planView(sub, DateTime.now())),
              loading: () => const PlanPlaceholder(),
              error: (_, _) => PlanPlaceholder(onRetry: () => ref.invalidate(subscriptionProvider)),
            ),
            const SizedBox(height: AppSpacing.sm),
            group([
              row(Icons.receipt_long_outlined, 'My plan', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanScreen()))),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Help & legal'),
            const SizedBox(height: AppSpacing.sm),
            group([
              row(Icons.help_outline_rounded, 'Help', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen()))),
              row(Icons.support_agent_rounded, 'Contact support', onTap: () => launchUrl(_supportEmail)),
              row(Icons.privacy_tip_outlined, 'Privacy policy', onTap: () => launchUrl(_privacyUrl, mode: LaunchMode.externalApplication)),
              row(Icons.description_outlined, 'Terms of service', onTap: () => launchUrl(_termsUrl, mode: LaunchMode.externalApplication)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const DeleteInfo(),
            const SizedBox(height: AppSpacing.md),
            group([
              row(Icons.logout_rounded, 'Sign out', onTap: () => _confirmSignOut(context, ref)),
              row(Icons.delete_outline_rounded, 'Delete account', color: AppColors.danger, onTap: () => _confirmDelete(context, ref)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            const Center(child: BrandMark(size: 22)),
            const SizedBox(height: 6),
            const Center(child: Text('Made by Vistrow Technologies', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
          ],
          )),
        ),
        ),
        ),
      ),
    );
  }
}
