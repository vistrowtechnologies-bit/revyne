import 'package:flutter/material.dart';
import '../photos/photo_providers.dart';
import '../insights/insights_repository.dart';
import '../google_reviews/google_reviews_repository.dart';
import '../google_content/content_repository.dart';
import '../shell/app_header.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/google/google_sign_in_service.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../gbp/gbp_repository.dart';
import '../shell/app_header.dart' show MenuAction;
import 'business_logo.dart';
import 'profile_panel.dart';
import 'profile_repository.dart';

/// Google tab. Until Google approves RevYne's Business Profile API access this
/// shows what connecting unlocks; afterwards it becomes reviews, posts and insights.
class GoogleProfileScreen extends ConsumerStatefulWidget {
  const GoogleProfileScreen({super.key});

  @override
  ConsumerState<GoogleProfileScreen> createState() => _GoogleProfileScreenState();
}

class _GoogleProfileScreenState extends ConsumerState<GoogleProfileScreen> {
  bool _busy = false;

  /// Uses the stored Google connection when there is one (no second consent),
  /// otherwise runs the Google consent flow; then the owner picks a profile.
  Future<void> _connect() async {
    // Taken before the long Google consent wait: `ref` must not be used once this page is closed,
    // but the container outlives it.
    final container = ProviderScope.containerOf(context);
    // Looked up through the container too: `ref` is not safe to use after the consent wait.
    String t(String key) => translate(container.read(appLanguageProvider), key);
    setState(() => _busy = true);
    String message;
    try {
      final repo = ref.read(gbpRepositoryProvider);
      var result = await repo.locations();
      if (result.status != ConnectStatus.ok || result.locations.isEmpty) result = await repo.connect();
      message = switch (result.status) {
        ConnectStatus.apiNotApproved => t('google.toast.notApproved'),
        ConnectStatus.missingScope => t('google.toast.missingScope'),
        ConnectStatus.ok when result.locations.isEmpty => t('google.toast.noProfile'),
        ConnectStatus.ok => await _pickAndLink(result.locations),
        _ => t('google.toast.connectFailed'),
      };
    } on GoogleCancelled {
      message = '';
    } on GbpException catch (e) {
      message = e.message;
    } catch (_) {
      message = t('google.toast.connectFailed');
    }
    // A fresh connection must refresh everything that was blocked by the expired access. Done BEFORE the
    // mounted check: the owner may leave this page during Google's consent screen, and the Home banner
    // must still clear. (Uses the container taken at the start, not `ref`, which is invalid after dispose.)
    container.invalidate(gbpProfileProvider);
    container.invalidate(googleReviewsProvider);
    container.invalidate(gbpPostsProvider);
    container.invalidate(gbpPhotosProvider);
    container.invalidate(allGbpPhotosProvider);
    container.invalidate(insightsProvider); // the whole family: 7, 28 and 90 day views
    if (!mounted) return;
    setState(() => _busy = false);
    if (message.isNotEmpty) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Shows the owner's Google profiles; links the chosen one. Returns the
  /// message to show ('' when the owner closed the sheet).
  Future<String> _pickAndLink(List<GbpLocationOption> locations) async {
    if (!mounted) return '';
    final choice = await showModalBottomSheet<GbpLocationOption>(
      context: context,
      useRootNavigator: true, // above the bottom bar, not inside the tab
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => LocationPickerSheet(locations: locations),
    );
    if (choice == null) return '';
    final result = await ref.read(gbpRepositoryProvider).claim(choice);
    switch (result.status) {
      case ConnectStatus.ok:
        ref.invalidate(myBusinessProvider);
        return tr(ref, 'google.toast.linked', args: {'title': choice.title});
      case ConnectStatus.locationTaken:
        return tr(ref, 'google.toast.taken');
      case ConnectStatus.alreadyHasBusiness:
        return tr(ref, 'google.toast.alreadyHas');
      case ConnectStatus.notFound:
        return tr(ref, 'google.toast.notFound');
      default:
        return tr(ref, 'google.toast.linkFailed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(myBusinessProvider).value;
    final verified = business?.isVerified ?? false;

    final unlocks = [
      (Icons.reviews_outlined, trWatch(ref, 'google.unlock.reviews.title'), trWatch(ref, 'google.unlock.reviews.body')),
      (Icons.add_photo_alternate_outlined, trWatch(ref, 'google.unlock.posts.title'), trWatch(ref, 'google.unlock.posts.body')),
      (Icons.insights_outlined, trWatch(ref, 'google.unlock.insights.title'), trWatch(ref, 'google.unlock.insights.body')),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'title.manageGoogleProfile')), actions: const [MenuAction()]),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(gbpProfileProvider);
            try {
              await ref.read(gbpProfileProvider.future);
            } catch (_) {
              // The panel shows the error itself.
            }
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
            children: [
              const SizedBox(height: AppSpacing.lg),
              if (!verified) GradientCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(16)),
                          child: BusinessLogo(name: business?.name, size: 48, radius: 14),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(AppRadius.chip),
                          ),
                          child: Text(
                            trWatch(ref, verified ? 'google.connected' : 'nav.notConnected'),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: AppFont.chip),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      verified ? business!.name : trWatch(ref, 'google.connectTitle'),
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.25),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      verified
                          ? [if (business!.city != null) business.city!, trWatch(ref, 'google.linked')].join(' · ')
                          : trWatch(ref, 'google.useAccount'),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: AppFont.cardTitle),
                    ),
                    if (!verified) ...[
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.violet),
                          onPressed: _busy ? null : _connect,
                          icon: _busy
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.link_rounded),
                          label: Text(trWatch(ref, 'home.connect.button')),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (verified) GoogleProfilePanel(onReconnect: _connect, reconnecting: _busy),
              if (!verified) ...[
                const SizedBox(height: AppSpacing.lg),
                SectionHeader(title: trWatch(ref, 'google.unlocks')),
                const SizedBox(height: AppSpacing.sm),
              ],
              for (final (icon, title, body) in verified ? const <(IconData, String, String)>[] : unlocks)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
                  child: AppCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconTile(icon),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                              const SizedBox(height: 4),
                              Text(body, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet listing the Business Profiles the Google account manages.
class LocationPickerSheet extends ConsumerWidget {
  const LocationPickerSheet({super.key, required this.locations});

  final List<GbpLocationOption> locations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 4),
              child: Text(trWatch(ref, 'google.choose.title'), style: Theme.of(context).textTheme.headlineSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Text(
                trWatch(ref, 'google.choose.body'),
                style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
                itemCount: locations.length,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.gutter),
                itemBuilder: (context, i) {
                  final l = locations[i];
                  return AppCard(
                    padding: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      onTap: l.takenByOther ? null : () => Navigator.of(context).pop(l),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            const IconTile(Icons.storefront_rounded),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l.title.isEmpty ? trWatch(ref, 'google.choose.unnamed') : l.title,
                                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle),
                                  ),
                                  if (l.city != null || l.takenByOther) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      l.takenByOther ? trWatch(ref, 'google.choose.taken') : l.city!,
                                      style: TextStyle(color: l.takenByOther ? AppColors.danger : AppColors.muted, fontSize: AppFont.body),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (!l.takenByOther) const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
