import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import 'home_i18n.dart';
import 'profile_completion.dart';

/// "Complete your profile": all six steps in order, a tick for each done one
/// and a button for each open one. The sheet closes first, then the app goes
/// to the screen where that step is fixed. Nothing is saved from here.
Future<void> showProfileCompletionSheet(BuildContext context, ProfileCompletion completion) {
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => ProfileCompletionSheet(
      completion: completion,
      onOpen: (route) {
        Navigator.of(sheetContext).pop();
        router.go(route);
      },
    ),
  );
}

class ProfileCompletionSheet extends ConsumerWidget {
  const ProfileCompletionSheet({super.key, required this.completion, required this.onOpen});

  final ProfileCompletion completion;
  final void Function(String route) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trWatch(ref, 'steps.title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
          const SizedBox(height: 4),
          Text('${completion.doneCount} of ${completion.total} steps done', style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
          const SizedBox(height: AppSpacing.sm),
          for (final s in completion.steps) _StepRow(step: s, onOpen: onOpen),
        ],
      ),
    );
  }
}

class _StepRow extends ConsumerWidget {
  const _StepRow({required this.step, required this.onOpen});

  final CompletionStep step;
  final void Function(String route) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = step.done;
    return Padding(
      key: ValueKey('completion-step-${step.key}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          label: done ? 'Done' : 'Not done',
          child: ExcludeSemantics(
            child: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? AppColors.success : AppColors.muted, size: 24),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(stepLabelWatch(ref, step), style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle, color: done ? AppColors.muted : AppColors.ink)),
            const SizedBox(height: 2),
            Text(step.reason, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            if (!done) ...[
              const SizedBox(height: AppSpacing.sm),
              CardActionButton(label: trWatch(ref, 'steps.doIt'), onPressed: () => onOpen(step.route)),
            ],
          ]),
        ),
      ]),
    );
  }
}
