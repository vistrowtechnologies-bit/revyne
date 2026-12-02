import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business.dart';
import 'phone.dart';
import 'review_link_card.dart';
import 'review_requests_repository.dart';

/// `+dial national-digits`, or `+digits` when the country is unknown or
/// the number does not start with its dial code.
String formatRequestPhone(String phone, String country) {
  final known = countries.where((c) => c.code == country);
  if (known.isEmpty) return '+$phone';
  final dial = known.first.dial;
  return phone.startsWith(dial) ? '+$dial ${phone.substring(dial.length)}' : '+$phone';
}

/// Review requests the owner opened in WhatsApp: latest 50, newest first.
/// Shown under the WhatsApp form on Get Reviews.
class ReviewRequestsList extends ConsumerWidget {
  const ReviewRequestsList({super.key, required this.business, this.launch, this.now});

  final Business business;

  /// Opens a wa.me link. Injectable so tests never launch anything.
  final Future<bool> Function(Uri uri)? launch;
  final DateTime? now;

  Future<void> _askAgain(BuildContext context, ReviewRequest r) async {
    final messenger = ScaffoldMessenger.of(context);
    // Same message and number as the first time. No new row: the list is unchanged.
    final text = reviewRequestMessage(business, customerName: r.name);
    final l = launch;
    final ok = l != null ? await l(whatsAppUri(text, r.phone)) : await openWhatsApp(text, phone: r.phone, international: true);
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('WhatsApp is not installed.')));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, ReviewRequest r) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(tr(ref, 'getReviews.recent.confirm.title')),
            content: Text(tr(ref, 'getReviews.recent.confirm.body')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(ref, 'common.cancel'))),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: Text(tr(ref, 'common.delete')),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;
    try {
      await ref.read(reviewRequestsRepositoryProvider).delete(r.id);
      ref.invalidate(reviewRequestsProvider);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't delete this request. Please try again.")));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(reviewRequestsProvider);
    // While reloading after a delete or a new request, keep showing the last list.
    final Widget body = async.when(
      skipLoadingOnReload: true,
      loading: () => Padding(padding: const EdgeInsets.all(AppSpacing.sm), child: Text(trWatch(ref, 'common.loading'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
      error: (_, _) => Row(
        children: [
          const Expanded(child: Text("Couldn't load your list.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => ref.invalidate(reviewRequestsProvider),
            child: Text(trWatch(ref, 'common.tryAgain')),
          ),
        ],
      ),
      data: (rows) => rows.isEmpty
          ? const _EmptyLog()
          : Column(children: [for (final r in rows) _RequestRow(request: r, now: now, onAskAgain: () => _askAgain(context, r), onDelete: () => _delete(context, ref, r))]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm), child: body),
        const SizedBox(height: 6),
        Text(
          trWatch(ref, 'getReviews.recent.note'),
          style: TextStyle(fontSize: AppFont.chip, color: AppColors.muted),
        ),
      ],
    );
  }
}

/// Empty request log: icon, bold line and a hint pointing at the form above.
class _EmptyLog extends ConsumerWidget {
  const _EmptyLog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          Icon(Icons.forum_outlined, size: 40, color: AppColors.violet),
          const SizedBox(height: AppSpacing.sm),
          Text(trWatch(ref, 'getReviews.recent.empty.title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w800, color: AppColors.ink)),
          const SizedBox(height: 4),
          const Text('Send your first request on WhatsApp above.', textAlign: TextAlign.center, style: TextStyle(fontSize: AppFont.body, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _RequestRow extends ConsumerWidget {
  const _RequestRow({required this.request, required this.now, required this.onAskAgain, required this.onDelete});

  final ReviewRequest request;
  final DateTime? now;
  final VoidCallback onAskAgain;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = request;
    final name = (r.name ?? '').isEmpty ? trWatch(ref, 'common.customer') : r.name!;
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body)),
                Text('${formatRequestPhone(r.phone, r.country)} · ${timeAgo(r.createdAt, now: now)}',
                    style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
              ],
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Ask $name again on WhatsApp',
          excludeSemantics: true,
          child: TextButton(
            onPressed: onAskAgain,
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(trWatch(ref, 'getReviews.recent.askAgain')),
          ),
        ),
        IconButton(
          tooltip: trWatch(ref, 'getReviews.recent.deleteAria', args: {'name': name}),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.muted),
        ),
      ],
    );
  }
}
