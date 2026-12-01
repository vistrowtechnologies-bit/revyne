// Side menu, in the style of the Dhanda app's drawer: business header, then
// cards that open screens RevYne already has. Nothing here is new backend or
// invented; every row goes to an existing screen. Opened from the Home menu
// button or by swiping in from the left edge.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../account/plan_screen.dart';
import '../account/preferences_screen.dart';
import '../activity/activity_screen.dart';
import '../auth/auth_repository.dart';
import '../business/business_repository.dart';
import '../google_profile/business_logo.dart';
import '../insights/insights_screen.dart';
import '../insights/keywords_screen.dart';
import '../reports/report_screen.dart';
import 'home_shell.dart' show pushInShell;
import '../templates/reply_templates.dart';

/// One row of the menu. Pure data so the list can be tested without a device.
class DrawerItem {
  const DrawerItem({required this.key, required this.icon, required this.title, required this.subtitle});
  final String key;
  final IconData icon;
  final String title;
  final String subtitle;
}

/// Rows in the order the owner chose (27 Nov): profile first, then reports and
/// settings, then Account.
List<DrawerItem> drawerItems() => const [
      DrawerItem(key: 'google', icon: Icons.storefront_rounded, title: 'Google Profile', subtitle: 'Edit your profile'),
      DrawerItem(key: 'report', icon: Icons.bar_chart_rounded, title: 'Reports', subtitle: 'Monthly growth report'),
      DrawerItem(key: 'stats', icon: Icons.insights_rounded, title: 'Google stats', subtitle: 'Views, actions, searches'),
      DrawerItem(key: 'keywords', icon: Icons.manage_search_rounded, title: 'Keywords', subtitle: 'Search terms you can use'),
      DrawerItem(key: 'plan', icon: Icons.calendar_month_rounded, title: 'My plan', subtitle: 'Subscription & billing'),
      DrawerItem(key: 'prefs', icon: Icons.tune_rounded, title: 'Preferences', subtitle: 'Business and replies'),
      DrawerItem(key: 'templates', icon: Icons.bookmarks_outlined, title: 'Reply templates', subtitle: 'Saved replies'),
      DrawerItem(key: 'activity', icon: Icons.history_rounded, title: 'Activity log', subtitle: 'What you and RevYne did'),
      DrawerItem(key: 'account', icon: Icons.person_outline_rounded, title: 'Account', subtitle: 'Photo, theme, help'),
    ];

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  void _open(BuildContext context, String key) {
    // Close the drawer first; then go where the row points.
    Scaffold.of(context).closeDrawer();
    switch (key) {
      case 'report':
        pushInShell(context, const ReportScreen());
      case 'stats':
        pushInShell(context, const InsightsScreen());
      case 'templates':
        pushInShell(context, const ReplyTemplatesScreen());
      case 'activity':
        pushInShell(context, const ActivityScreen());
      case 'keywords':
        pushInShell(context, const KeywordsScreen());
      case 'plan':
        pushInShell(context, const PlanScreen());
      case 'prefs':
        pushInShell(context, const PreferencesScreen());
      case 'account':
        context.go(Routes.account);
      case 'google':
        context.go(Routes.google);
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(myBusinessProvider).value;
    final items = drawerItems();
    return Drawer(
      backgroundColor: AppColors.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('drawer-header'),
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 14, 16, 14),
            decoration: BoxDecoration(gradient: AppColors.brandGradient),
            // Logo and name side by side, so the header stays one short row.
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                  child: BusinessLogo(name: business?.name, size: 48, radius: 15),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        business?.name ?? 'Your business',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: AppFont.section, height: 1.2),
                      ),
                      if (business?.city != null) Text(business!.city!, style: const TextStyle(color: Colors.white70, fontSize: AppFont.chip)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
              children: [
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, it) in items.indexed) ...[
                        if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                        ListTile(
                          key: Key('drawer-${it.key}'),
                          dense: true,
                          visualDensity: const VisualDensity(vertical: -1),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          leading: IconTile(it.icon, size: 38),
                          title: Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                          subtitle: Text(it.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                          onTap: () => _open(context, it.key),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Material(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(20),
                  child: ListTile(
                    key: const Key('drawer-signout'),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    leading: const Icon(Icons.logout_rounded, color: AppColors.danger),
                    title: const Text('Sign out', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w800)),
                    onTap: () => _signOut(context, ref),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
