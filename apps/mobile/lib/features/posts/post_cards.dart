// Cards for the Posts tab: thumbnail on the left, caption (3 lines) on the
// right, one status line underneath. Tapping a card opens the detail screen.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../google_content/content_sections.dart';
import 'post_data.dart';
import 'post_filters.dart';

Color toneColor(StatusTone t) => switch (t) {
      StatusTone.amber => AppColors.warningText,
      StatusTone.green => AppColors.success,
      StatusTone.red => AppColors.danger,
      StatusTone.muted => AppColors.muted,
    };

/// Retry a failed scheduled post. Uses the server's schedule_retry; if that
/// isn't available yet, opens the create flow with the same text so the owner
/// is never stuck.
Future<void> retryFailedPost(BuildContext context, WidgetRef ref, PostItem item) async {
  final id = item.scheduledPost?.id;
  if (id == null) return;
  final messenger = ScaffoldMessenger.of(context);
  final client = ref.read(supabaseProvider);
  // Retrying sends the post to Google, so the owner confirms first.
  final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Post this on Google now?'),
          content: const Text('It will be sent to your Google profile again within a few minutes. Google checks posts first.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Post now')),
          ],
        ),
      ) ??
      false;
  if (!ok || !context.mounted) return;
  final r = await retryScheduledPost(client, id);
  if (!context.mounted) return;
  switch (r.outcome) {
    case RetryOutcome.ok:
      ref.invalidate(scheduledPostsProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Trying again. It will post within a few minutes.')));
    case RetryOutcome.invalid:
      messenger.showSnackBar(SnackBar(content: Text(r.message ?? 'Could not retry this post.')));
    case RetryOutcome.fallback:
      await startNewPost(context, ref, initialText: item.text, initialBrief: item.title);
  }
}

class PostThumb extends StatelessWidget {
  const PostThumb({super.key, required this.item, this.size = 72});
  final PostItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = item.kind == PostItemKind.idea ? Icons.lightbulb_outline_rounded : Icons.campaign_outlined;
    final fallback = IconTile(icon, size: size);
    final url = item.photoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class PostCard extends ConsumerWidget {
  const PostCard({super.key, required this.item, required this.onTap});
  final PostItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = statusLineFor(item);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          PostThumb(item: item),
          const SizedBox(width: AppSpacing.gutter),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                item.cardText.isEmpty ? 'No caption' : item.cardText,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppFont.cardTitle, height: 1.3),
              ),
              const SizedBox(height: 8),
              Text(status.text, style: TextStyle(color: toneColor(status.tone), fontWeight: FontWeight.w700, fontSize: AppFont.chip)),
              if (item.kind == PostItemKind.failed) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: CardActionButton(
                    label: 'Retry',
                    icon: Icons.refresh_rounded,
                    small: true,
                    onPressed: () => retryFailedPost(context, ref, item),
                  ),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
