import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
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

class _TodoSheet extends ConsumerWidget {
  const _TodoSheet({required this.verified, required this.unread});

  final bool verified;
  final int unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(trWatch(ref, 'home.week.title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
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
  // Taken only once the stored numbers are loaded, so Save never writes the defaults over them.
  WeeklyTargets? _edit;

  void _set(WeeklyTargets next) => setState(() => _edit = next);

  void _save() {
    final t = _edit;
    if (t == null) return;
    final nav = Navigator.of(context);
    // Close at once; the device copy and the account catch up in the background.
    final saving = ref.read(weeklyTargetsProvider.notifier).save(t);
    nav.pop();
    saving.catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    if (_edit == null) {
      final ready = ref.watch(weeklyTargetsReadyProvider);
      if (!ready.isLoading) {
        _edit = ref.read(weeklyTargetsProvider);
      } else {
        return const Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: Center(child: CircularProgressIndicator(key: Key('targets-loading'))),
        );
      }
    }
    final _t = _edit!; // ignore: no_leading_underscores_for_local_identifiers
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
                Expanded(child: Text(trWatch(ref, 'targets.title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section))),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
                  child: Text(trWatch(ref, 'common.cancel'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
                ),
              ],
            ),
            Text(
              trWatch(ref, 'targets.intro'),
              style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _StepperRow(label: trWatch(ref, 'targets.reply'), value: _t.reply, onChanged: (v) => _set(_edit!.copyWith(reply: v))),
                    _StepperRow(label: trWatch(ref, 'targets.ask'), value: _t.ask, onChanged: (v) => _set(_edit!.copyWith(ask: v))),
                    _StepperRow(label: trWatch(ref, 'targets.photo'), value: _t.photo, onChanged: (v) => _set(_edit!.copyWith(photo: v))),
                    _StepperRow(label: trWatch(ref, 'targets.post'), value: _t.post, onChanged: (v) => _set(_edit!.copyWith(post: v))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => _set(WeeklyTargets.defaults),
              style: TextButton.styleFrom(foregroundColor: AppColors.violet, minimumSize: const Size(48, 48)),
              child: Text(trWatch(ref, 'common.reset'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
            ),
            GradientButton(label: trWatch(ref, 'common.save'), onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _StepperRow extends ConsumerWidget {
  const _StepperRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                Text(trWatch(ref, 'targets.perWeek'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
              ],
            ),
          ),
          _RoundButton(
            icon: Icons.remove_rounded,
            tooltip: trWatch(ref, 'targets.fewer', args: {'what': lower}),
            onPressed: value <= weeklyTargetMin ? null : () => onChanged(value - 1),
          ),
          SizedBox(
            width: 48,
            child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
          ),
          _RoundButton(
            icon: Icons.add_rounded,
            tooltip: trWatch(ref, 'targets.more', args: {'what': lower}),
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
