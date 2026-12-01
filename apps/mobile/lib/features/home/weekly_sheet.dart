import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'weekly.dart';
import 'weekly_card.dart';
import 'weekly_targets.dart';

/// The weekly to-do as a bottom sheet (opened from Home's progress strip). It
/// reuses the card's rows and its Targets button, so it always shows the same
/// tasks. Its buttons close the sheet before they navigate.
Future<void> showWeeklyTodoSheet(BuildContext context, {required bool verified, required int unread}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheetContext) => _TodoSheet(verified: verified, unread: unread),
  );
}

class _TodoSheet extends StatelessWidget {
  const _TodoSheet({required this.verified, required this.unread});

  final bool verified;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Weekly to-do', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
          const SizedBox(height: 4),
          WeeklyTodoBody(unread: unread, verified: verified, onNavigate: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// The "Targets" bottom sheet: one stepper per task, Save pinned at the bottom.
/// Saving updates the card, the strip and the to-do sheet at once.
Future<void> showWeeklyTargetsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => const WeeklyTargetsSheet(),
  );
}

class WeeklyTargetsSheet extends ConsumerStatefulWidget {
  const WeeklyTargetsSheet({super.key});

  @override
  ConsumerState<WeeklyTargetsSheet> createState() => _WeeklyTargetsSheetState();
}

class _WeeklyTargetsSheetState extends ConsumerState<WeeklyTargetsSheet> {
  late WeeklyTargets _t = ref.read(weeklyTargetsProvider);

  void _set(WeeklyTargets next) => setState(() => _t = next);

  Future<void> _save() async {
    final nav = Navigator.of(context);
    await ref.read(weeklyTargetsProvider.notifier).save(_t);
    if (nav.mounted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Weekly targets', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section))),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
                  child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
                ),
              ],
            ),
            const Text(
              'Pick numbers that feel easy. They only change what the to-do counts; nothing is posted or sent for you.',
              style: TextStyle(color: AppColors.muted, fontSize: AppFont.body),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _StepperRow(label: 'Replies to reviews', value: _t.reply, onChanged: (v) => _set(_t.copyWith(reply: v))),
                    _StepperRow(label: 'Review requests', value: _t.ask, onChanged: (v) => _set(_t.copyWith(ask: v))),
                    _StepperRow(label: 'Photos', value: _t.photo, onChanged: (v) => _set(_t.copyWith(photo: v))),
                    _StepperRow(label: 'Posts approved', value: _t.post, onChanged: (v) => _set(_t.copyWith(post: v))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => _set(WeeklyTargets.defaults),
              style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
              child: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
            ),
            GradientButton(label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final lower = label.toLowerCase();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                const Text('per week', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
              ],
            ),
          ),
          _RoundButton(
            icon: Icons.remove_rounded,
            tooltip: 'Fewer $lower',
            onPressed: value <= weeklyTargetMin ? null : () => onChanged(value - 1),
          ),
          SizedBox(
            width: 48,
            child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
          ),
          _RoundButton(
            icon: Icons.add_rounded,
            tooltip: 'More $lower',
            onPressed: value >= weeklyTargetMax ? null : () => onChanged(value + 1),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        fixedSize: const Size(40, 40),
        minimumSize: const Size(40, 40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: AppColors.violet,
        side: BorderSide(color: onPressed == null ? AppColors.violet50 : AppColors.violet200),
      ),
    );
  }
}
