import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_profile/profile_repository.dart';
import 'home_sections.dart';
import 'profile_completion.dart';

/// Linked profiles only. Hidden while loading, on error and once all six steps are done.
class ProfileCompletionCard extends ConsumerWidget {
  const ProfileCompletionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(gbpProfileProvider);
    if (p.hasError) return const SizedBox.shrink();
    final v = p.value;
    if (v == null) {
      return const HomeSection(
        title: 'Complete your profile',
        child: AppCard(
          padding: EdgeInsets.all(18),
          child: SkeletonPulse(
            label: 'Loading your profile steps',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SkLine(0.9, height: 8), SizedBox(height: 14), SkLine(0.5, height: 14), SizedBox(height: 8), SkLine(0.7, height: 12)]),
          ),
        ),
      );
    }
    final c = profileCompletion(v);
    final next = c?.next;
    if (c == null || next == null) return const SizedBox.shrink();
    return HomeSection(
      title: 'Complete your profile',
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            label: '${c.doneCount} of ${c.total} steps done',
            child: ExcludeSemantics(
              child: Row(children: [
                for (final (i, s) in c.steps.indexed) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      key: ValueKey('completion-segment-${s.key}'),
                      height: 8,
                      decoration: BoxDecoration(color: s.done ? AppColors.success : AppColors.line, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text('${c.doneCount} of ${c.total} steps', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          const SizedBox(height: 2),
          Text('Next: ${next.label}', style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
          const SizedBox(height: AppSpacing.gutter),
          Align(
            alignment: Alignment.centerLeft,
            child: CardActionButton(label: 'Do it', onPressed: () => context.go(next.route)),
          ),
        ]),
      ),
    );
  }
}
