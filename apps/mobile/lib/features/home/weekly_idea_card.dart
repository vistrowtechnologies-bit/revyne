// Home "This week's idea" card (linked profiles only). The idea is an AI draft:
// "Review & post" opens the create-post screen with it pre-filled, and nothing
// is posted until the owner confirms there.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_sections.dart';
import 'home_sections.dart';
import 'weekly_idea.dart';

const weeklyIdeaDraftNote = 'An AI draft for you to edit. Nothing is posted until you review it and confirm.';

class WeeklyIdeaCard extends ConsumerStatefulWidget {
  const WeeklyIdeaCard({super.key});

  @override
  ConsumerState<WeeklyIdeaCard> createState() => _WeeklyIdeaCardState();
}

class _WeeklyIdeaCardState extends ConsumerState<WeeklyIdeaCard> {
  String? _busy; // 'another' | 'dismiss'
  String? _note;
  bool _hidden = false;

  Future<void> _another(Suggestion s) async {
    setState(() {
      _busy = 'another';
      _note = null;
    });
    try {
      final r = await ref.read(weeklyIdeaRepositoryProvider).another(s.id);
      if (!mounted) return;
      if (r.limit != null) {
        setState(() => _note = r.limit);
      } else {
        ref.invalidate(weeklyIdeaProvider);
      }
    } catch (e) {
      if (mounted) setState(() => _note = e is WeeklyIdeaException ? e.message : tr(ref, 'idea.anotherFailed'));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _dismiss(Suggestion s) async {
    setState(() {
      _busy = 'dismiss';
      _hidden = true;
    });
    final repo = ref.read(weeklyIdeaRepositoryProvider);
    try {
      await repo.dismiss(s.id);
    } catch (_) {
      // Hidden for now; it may come back on reload.
    }
    if (mounted) ref.invalidate(weeklyIdeaProvider);
  }

  Future<void> _review(Suggestion s) async {
    final repo = ref.read(weeklyIdeaRepositoryProvider);
    await startNewPost(
      context,
      ref,
      initialBrief: s.topic,
      initialText: s.summary,
      afterSent: () async {
        try {
          await repo.markUsed(s.id);
        } catch (_) {
          // The post is already sent; failing to mark the idea used is not worth an error.
        }
        ref.invalidate(weeklyIdeaProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final async = ref.watch(weeklyIdeaProvider);
    final s = async.value;
    if (async.hasError && s == null) return _error(async.error);
    if (s == null) {
      if (async.isLoading) return HomeSection(title: trWatch(ref, 'idea.title'), child: ListSkeleton(rows: 2, label: "Loading this week's idea"));
      return const SizedBox.shrink();
    }
    return HomeSection(title: trWatch(ref, 'idea.title'), child: _idea(s));
  }

  Widget _error(Object? error) {
    final msg = error is WeeklyIdeaException ? error.message : trWatch(ref, 'idea.loadError');
    return HomeSection(
      title: trWatch(ref, 'idea.title'),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Row(children: [
          const IconTile(Icons.cloud_off_rounded, background: AppColors.warningSoft, foreground: AppColors.warningText),
          const SizedBox(width: AppSpacing.gutter),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(trWatch(ref, 'idea.notReady'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
              Text(msg, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
            ]),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: TextButton.icon(
              onPressed: () => ref.invalidate(weeklyIdeaProvider),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(trWatch(ref, 'common.retry')),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _idea(Suggestion s) {
    final busy = _busy != null;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(s.isFestival ? Icons.celebration_outlined : Icons.lightbulb_outline_rounded),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (s.isFestival) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: StatusPill(label: (s.festival ?? '').trim().isEmpty ? trWatch(ref, 'idea.festival') : trWatch(ref, 'idea.festivalNamed', args: {'name': s.festival!.trim()}), background: AppColors.warningSoft, foreground: AppColors.warningText),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(s.topic, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                const SizedBox(height: 4),
                Text(s.summary, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                if (s.imageHint.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Expanded(child: Text(trWatch(ref, 'idea.photoIdea', args: {'hint': s.imageHint}), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
                  ]),
                ],
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(trWatch(ref, 'idea.note'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          if (_note != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(_note!, style: const TextStyle(color: AppColors.warningText, fontWeight: FontWeight.w700, fontSize: AppFont.chip)),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: CardActionButton(label: trWatch(ref, 'idea.reviewPost'), icon: Icons.edit, onPressed: busy ? null : () => _review(s)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => _another(s),
                icon: _busy == 'another'
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(trWatch(ref, 'idea.another'), maxLines: 1)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: busy ? null : () => _dismiss(s), child: Text(trWatch(ref, 'common.notNow')))),
          ]),
        ],
      ),
    );
  }
}
