import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../google_profile/profile_repository.dart';
import 'content_i18n.dart';
import 'content_repository.dart';
import 'create_post_screen.dart';
import 'photo_guide_sheet.dart';
import 'photo_screens.dart';
import '../../core/widgets/skeleton.dart';

Future<bool> _confirm(BuildContext context, String title, String body, String action, {bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(trCtx(context, 'common.cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: danger ? TextButton.styleFrom(foregroundColor: AppColors.danger) : null,
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Opens the create-post screen; refreshes posts and score after posting.
Future<void> startNewPost(BuildContext context, WidgetRef ref, {String? initialBrief, String? initialText, Future<void> Function()? afterSent, ({Uint8List bytes, bool png})? initialPhoto}) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await CreatePostScreen.open(context, initialBrief: initialBrief, initialText: initialText, afterSent: afterSent, initialPhoto: initialPhoto);
  if (result == 'posted') {
    ref.invalidate(gbpProfileProvider);
    messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'createPost.toast.posted'))));
  } else if (result == 'scheduled') {
    messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'createPost.toast.scheduled'))));
  }
}

/// Pick → choose where it belongs → upload → send to Google.
Future<void> startAddPhoto(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final photo = await pickPhoto(context);
  if (photo == null || !context.mounted) return;
  if (!await confirmPhotoRules(context, photo.bytes, png: photo.png) || !context.mounted) return;
  final category = await showModalBottomSheet<PhotoCategory>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(photo.bytes, height: 160, width: double.infinity, fit: BoxFit.cover)),
          const SizedBox(height: AppSpacing.md),
          Text(tr(ref, 'photos.whatShows'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            for (final c in PhotoCategory.values) SelectChip(label: tr(ref, c.key), selected: false, onTap: () => Navigator.pop(context, c)),
          ]),
          const SizedBox(height: AppSpacing.sm),
          const Text("Pick what it shows. You'll confirm before it goes to Google.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
        ]),
      ),
    ),
  );
  if (category == null) return;
  if (!context.mounted) return;
  // The photo goes to the public Google profile, so the owner confirms first.
  if (!await _confirm(context, tr(ref, 'photos.confirm.title'), 'It will be added to your Google profile as ${category.label}. Google checks photos first, so it can take 24 to 48 hours to appear.', tr(ref, 'photos.add'))) return;
  messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'photos.toast.uploading'))));
  try {
    final repo = ref.read(contentRepositoryProvider);
    final business = await ref.read(myBusinessProvider.future);
    final path = await repo.upload(business!.id, photo.bytes, png: photo.png);
    await repo.addPhoto(path, category);
    ref.invalidate(gbpPhotosProvider);
    ref.invalidate(gbpProfileProvider);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr(ref, 'photos.toast.added'))));
  } on ContentException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  }
}

class PostsSection extends ConsumerWidget {
  const PostsSection({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, GbpPost p) async {
    if (!await _confirm(context, tr(ref, 'posts.detail.deleteTitle'), tr(ref, 'posts.detail.deleteBody'), tr(ref, 'common.delete'), danger: true)) return;
    try {
      await ref.read(contentRepositoryProvider).deletePost(p.name);
      ref.invalidate(gbpPostsProvider);
      ref.invalidate(gbpProfileProvider);
    } on ContentException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, ScheduledPost s) async {
    if (!await _confirm(context, tr(ref, 'home.nextPost.confirmTitle'), tr(ref, 'home.nextPost.confirmBody'), tr(ref, 'home.nextPost.confirmAction'), danger: true)) return;
    try {
      await ref.read(contentRepositoryProvider).cancelScheduled(s.id);
      ref.invalidate(scheduledPostsProvider);
    } on ContentException catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(gbpPostsProvider);
    final scheduled = ref.watch(scheduledPostsProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GradientButton(label: 'Create a post', icon: Icons.edit_note_rounded, onPressed: () => startNewPost(context, ref)),
        const SizedBox(height: AppSpacing.gutter),
        for (final s in scheduled) _ScheduledCard(item: s, onCancel: s.status == 'pending' ? () => _cancel(context, ref, s) : null),
        posts.when(
          loading: () => const ListSkeleton(rows: 2, avatar: false, label: 'Loading posts'),
          error: (e, _) => Text(e is ContentException ? e.message : "Couldn't load posts.", style: const TextStyle(color: AppColors.muted)),
          data: (items) => items.isEmpty
              ? EmptyState(
                  icon: Icons.campaign_outlined,
                  title: trWatch(ref, 'posts.posted.empty.title'),
                  body: trWatch(ref, 'posts.posted.empty.body'),
                )
              : Column(children: [for (final p in items.take(5)) _PostCard(post: p, onDelete: () => _delete(context, ref, p))]),
        ),
      ],
    );
  }
}

String _scheduledLabel(DateTime d) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

class _ScheduledCard extends ConsumerWidget {
  const _ScheduledCard({required this.item, this.onCancel});
  final ScheduledPost item;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failed = item.status == 'failed';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
        borderColor: failed ? AppColors.danger.withValues(alpha: 0.35) : AppColors.violet200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              failed
                  ? StatusPill(label: trWatch(ref, 'posts.tab.notPosted'), background: AppColors.dangerSoft, foreground: AppColors.danger, dot: true)
                  : StatusPill(
                      label: trWatch(ref, item.status == 'publishing' ? 'common.postingNow' : 'common.scheduled'),
                      background: AppColors.violet50,
                      foreground: AppColors.violet700,
                      dot: true,
                    ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('${trWatch(ref, item.type.key)} · ${_scheduledLabel(item.publishAt)}',
                    overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
              ),
              if (onCancel != null) IconButton(tooltip: trWatch(ref, 'common.cancel'), onPressed: onCancel, icon: const Icon(Icons.close_rounded, color: AppColors.muted)),
            ]),
            if (item.title != null) Text(item.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
            Text(item.summary, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.body, height: 1.45)),
            if (failed && item.error != null) ...[
              const SizedBox(height: 6),
              Text(item.error!, style: const TextStyle(color: AppColors.danger, fontSize: AppFont.chip)),
            ],
          ],
        ),
      ),
    );
  }
}

class _PostCard extends ConsumerWidget {
  const _PostCard({required this.post, required this.onDelete});
  final GbpPost post;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = post;
    final (label, bg, fg) = switch (p.state) {
      'LIVE' => ('Live', AppColors.successSoft, AppColors.success),
      'REJECTED' => (trWatch(ref, 'posts.status.rejected'), AppColors.dangerSoft, AppColors.danger),
      _ => (trWatch(ref, 'posts.status.checking'), AppColors.amberSoft, AppColors.warningText),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: p.searchUrl == null ? null : () => launchUrl(Uri.parse(p.searchUrl!), mode: LaunchMode.externalApplication),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (p.photoUrl != null)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
                child: Image.network(p.photoUrl!, height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    StatusPill(label: label, background: bg, foreground: fg, dot: true),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text('${trWatch(ref, p.type.key)} · ${timeAgo(p.createdAt)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
                    IconButton(tooltip: trWatch(ref, 'common.delete'), onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.muted)),
                  ]),
                  if (p.title != null) Text(p.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                  Text(p.summary, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppFont.body, height: 1.45)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PhotosSection extends ConsumerWidget {
  const PhotosSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(gbpPhotosProvider);
    final total = page.value?.total ?? 0;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(
                page.value == null ? trWatch(ref, 'nav.photos') : '$total photo${total == 1 ? '' : 's'} on Google',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle),
              ),
            ),
            TextButton.icon(onPressed: () => startAddPhoto(context, ref), icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(trWatch(ref, 'common.add'))),
          ]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showPhotoGuide(context),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
              label: Text(trWatch(ref, 'photoGuide.label')),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          page.when(
            loading: () => const _PhotosSkeleton(),
            error: (e, _) => Text(e is ContentException ? e.message : "Couldn't load photos.", style: const TextStyle(color: AppColors.muted)),
            data: (p) => p.photos.isEmpty
                ? const Text('Add photos of your shop, work and team — profiles with photos get more calls.', style: TextStyle(color: AppColors.muted))
                : PhotoGrid(photos: p.photos.take(9).toList()),
          ),
          if ((page.value?.photos.length ?? 0) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Expanded(child: Text(trWatch(ref, 'photos.tapFull'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
                if (total > 9)
                  TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AllPhotosScreen())),
                    child: Text('See all $total'),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}

class _PhotosSkeleton extends StatelessWidget {
  const _PhotosSkeleton();

  @override
  Widget build(BuildContext context) => SkeletonPulse(
        label: 'Loading photos',
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [for (var i = 0; i < 6; i++) const Sk(height: 100, radius: 12)],
        ),
      );
}
