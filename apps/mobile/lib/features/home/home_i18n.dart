// Small helpers for the Home tab's translated strings (plurals and the week delta).
// Keys come from the web app (lib/core/i18n); English output matches the old text.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import 'dashboard.dart';
import 'profile_completion.dart';
import 'weekly.dart';

/// Key `base.one` for 1, else `base.other`, with {n} filled in Indian grouping.
/// Rebuilds the widget when the language changes (use in build()).
String trPluralWatch(WidgetRef ref, String base, int n, {Map<String, String> args = const {}}) =>
    trWatch(ref, '$base.${n == 1 ? 'one' : 'other'}', args: {'n': groupIndian(n), ...args});

/// Translated twin of [weekDelta].
String weekDeltaWatch(WidgetRef ref, int current, int previous) {
  if (current == previous) return trWatch(ref, 'common.sameAsLastWeek');
  if (previous == 0) return trWatch(ref, 'common.newThisWeek');
  final d = current - previous;
  return trWatch(ref, 'common.vsLastWeek', args: {'d': '${d > 0 ? '+' : '−'}${d.abs()}'});
}

/// Label of a profile step. Steps without a matching web key stay English.
String stepLabelWatch(WidgetRef ref, CompletionStep s) => switch (s.key) {
      'description' => trWatch(ref, 'steps.description'),
      'hours' => trWatch(ref, 'steps.hours'),
      'phone' => trWatch(ref, 'steps.phone'),
      'website' => trWatch(ref, 'steps.website'),
      'photos' => trWatch(ref, 'steps.photos', args: {'n': '3'}),
      _ => s.label,
    };

/// Translates a weekly task's title, button and the detail lines that have a web key.
/// The ask, photo and post count lines use the web's "this week" keys (same English). The reply count line
/// keeps its English wording (the web's has no "this week" in it).
WeeklyTask translateTaskWatch(WidgetRef ref, WeeklyTask t) {
  final k = switch (t.key) {
    WeeklyKey.reply => 'week.reply',
    WeeklyKey.ask => 'week.ask',
    WeeklyKey.photo => 'week.photo',
    WeeklyKey.post => 'week.post',
    WeeklyKey.connect => 'week.connect',
  };
  const details = {
    'Checking your reviews…': 'week.reply.checking',
    'No reviews are waiting for a reply': 'week.reply.none',
    'Checking your requests…': 'week.ask.checking',
    'Needed to read reviews, post and add photos': 'week.connect.detail',
  };
  final dk = details[t.detail];
  final counted = t.count != null && (t.key == WeeklyKey.ask || t.key == WeeklyKey.photo || t.key == WeeklyKey.post);
  final detail = counted
      ? trWatch(ref, '$k.progress.${t.target == 1 ? 'one' : 'other'}', args: {'done': '${t.count}', 'target': '${t.target}'})
      : (dk == null ? t.detail : trWatch(ref, dk));
  return WeeklyTask(
    key: t.key,
    title: trWatch(ref, '$k.title'),
    detail: detail,
    count: t.count,
    target: t.target,
    done: t.done,
    actionLabel: trWatch(ref, '$k.action'),
    action: t.action,
  );
}
