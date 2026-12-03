import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_profile/profile_repository.dart';
import 'home_i18n.dart';
import 'home_sections.dart';
import 'profile_completion.dart';
import 'profile_completion_sheet.dart';

/// In-memory, per app run: the last step count this card saw and whether the
/// "Profile complete" tile has been shown. The tile appears once, only when the
/// count rises to 6 while the app is open; it never shows for a profile that
/// was already complete at start.
class CompletionSession {
  static int? lastCount;
  static bool tileShown = false;

  @visibleForTesting
  static void reset() {
    lastCount = null;
    tileShown = false;
  }
}

/// Linked profiles only. Hidden while on error and once all six steps are done
/// (apart from the one-time "Profile complete" tile). Tap anywhere on the card
/// for the full list of steps.
class ProfileCompletionCard extends ConsumerStatefulWidget {
  const ProfileCompletionCard({super.key});

  @override
  ConsumerState<ProfileCompletionCard> createState() => _ProfileCompletionCardState();
}

class _ProfileCompletionCardState extends ConsumerState<ProfileCompletionCard> {
  bool _showTile = false;

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(gbpProfileProvider);
    if (p.hasError) return const SizedBox.shrink();
    final v = p.value;
    if (v == null) {
      return HomeSection(
        title: trWatch(ref, 'steps.title'),
        child: const AppCard(
          padding: EdgeInsets.all(18),
          child: SkeletonPulse(
            label: 'Loading your profile steps',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkLine(0.9, height: 8), SizedBox(height: 14), SkLine(0.5, height: 14), SizedBox(height: 8), SkLine(0.7, height: 12)]),
          ),
        ),
      );
    }
    final c = profileCompletion(v);
    if (c == null) return const SizedBox.shrink();
    final previous = CompletionSession.lastCount;
    CompletionSession.lastCount = c.doneCount;
    if (c.complete && previous != null && previous < c.total && !CompletionSession.tileShown) {
      CompletionSession.tileShown = true;
      _showTile = true;
    }
    final next = c.next;
    if (next == null) {
      if (!_showTile) return const SizedBox.shrink();
      return HomeSection(
        title: trWatch(ref, 'steps.title'),
        child: AppCard(
          key: const ValueKey('completion-done-tile'),
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 24),
            const SizedBox(width: 12),
            const Expanded(child: Text('Profile complete \u2014 nice work', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
          ]),
        ),
      );
    }
    _showTile = false;
    return HomeSection(
      title: trWatch(ref, 'steps.title'),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        onTap: () => showProfileCompletionSheet(context, c),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            label: '${c.doneCount} of ${c.total} steps done',
            child: ExcludeSemantics(
              child: Row(children: [
                for (final (i, s) in c.steps.indexed) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: AnimatedContainer(
                      key: ValueKey('completion-segment-${s.key}'),
                      duration: AppMotion.of(context, AppMotion.fast),
                      height: 8,
                      decoration: BoxDecoration(color: s.done ? AppColors.success : AppColors.line, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text(trWatch(ref, 'steps.count', args: {'done': '${c.doneCount}', 'total': '${c.total}'}), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          const SizedBox(height: 2),
          Text(trWatch(ref, 'steps.next', args: {'label': stepLabelWatch(ref, next)}), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
          const SizedBox(height: AppSpacing.gutter),
          Align(
            alignment: Alignment.centerLeft,
            child: CardActionButton(label: trWatch(ref, 'steps.doIt'), onPressed: () => context.go(next.route)),
          ),
        ]),
      ),
    );
  }
}
