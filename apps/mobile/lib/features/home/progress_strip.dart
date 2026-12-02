// Home progress strip (Zepto's "unlock free delivery" idea, made calm): a thin
// strip above the tab bar with this week's to-do progress. It never nags: the
// owner can close it and it stays away until next Monday.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import 'weekly.dart';

const progressStripPrefsKey = 'progress_strip_hidden_week';

/// Extra bottom room the Home list needs while the strip is shown.
const progressStripListPadding = 60.0;

/// The Monday of [now]'s week as "yyyy-mm-dd" (what "hidden this week" stores).
String mondayOf(DateTime now) {
  // Calendar arithmetic, not a 24 h subtraction, so a daylight-saving change cannot land on 23:00 of the day before.
  final d = DateTime(now.year, now.month, now.day - (now.weekday - DateTime.monday));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// Whether the strip shows. Hidden while loading, when everything is done, and
/// when dismissed this week. An unlinked profile still shows it (the to-do then
/// has the Connect task).
bool progressStripVisible(WeeklyProgress p, {required String? hiddenWeek, required DateTime now}) =>
    !p.loading && p.total > 0 && p.done < p.total && hiddenWeek != mondayOf(now);

/// Reads the saved "hidden for this week" value. Never throws: without storage
/// the strip simply shows again next time.
Future<String?> loadProgressStripHiddenWeek() async {
  try {
    return (await SharedPreferences.getInstance()).getString(progressStripPrefsKey);
  } catch (_) {
    return null;
  }
}

Future<void> saveProgressStripHiddenWeek(String week) async {
  try {
    await (await SharedPreferences.getInstance()).setString(progressStripPrefsKey, week);
  } catch (_) {
    // Fine: it stays hidden for this session at least.
  }
}

class ProgressStrip extends ConsumerWidget {
  const ProgressStrip({super.key, required this.progress, required this.onOpen, required this.onClose});

  final WeeklyProgress progress;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = '${progress.done} of ${progress.total} done in 7 days';
    return Semantics(
      container: true,
      label: text,
      child: Material(
        key: const ValueKey('progress-strip'),
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: AppColors.violet200)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('progress-strip-open'),
          onTap: onOpen,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 14),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(text, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip, color: AppColors.ink)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(trWatch(ref, 'home.week.seeLeft'), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip, color: AppColors.violet)),
                  IconButton(
                    tooltip: 'Hide until next week',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      value: progress.total == 0 ? 0 : progress.done / progress.total,
                      backgroundColor: AppColors.violet50,
                    ),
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
