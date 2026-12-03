import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../shell/app_header.dart' show MenuAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/range_calendar.dart';
import '../../core/format.dart';
import '../../core/widgets/ui.dart';
import '../reports/report_screen.dart';
import 'insights_repository.dart';
import 'keyword_advice.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/skeleton.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _short(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String _day(DateTime d) => '${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} ${_short(d)}';

/// Small "▲ 12%" / "▼ 5%" badge; nothing when there's no earlier data.
class ChangeBadge extends StatelessWidget {
  const ChangeBadge({super.key, required this.now, required this.before, this.onDark = false});
  final int now;
  final int before;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final pct = percentChange(now, before);
    if (pct == null) return const SizedBox.shrink();
    final up = pct >= 0;
    final color = onDark ? Colors.white : (up ? AppColors.success : AppColors.danger);
    return Text('${up ? '▲' : '▼'} ${pct.abs()}%', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: AppFont.chip));
  }
}

/// Google tab card: last 28 days at a glance; opens the full screen.
class InsightsCard extends ConsumerWidget {
  const InsightsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(insightsProvider(last28Days));
    final v = async.value;
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const InsightsScreen())),
      child: Row(
        children: [
          const IconTile(Icons.insights_rounded),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v == null
                      ? (async.hasError ? trWatch(ref, 'google.unlock.insights.title') : trWatch(ref, 'google.stats.loading'))
                      : '${v.totals.views} views · ${v.totals.actions} actions',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle),
                ),
                const SizedBox(height: 2),
                Text(
                  v == null
                      ? (async.hasError ? (async.error is InsightsException ? (async.error as InsightsException).message : trWatch(ref, 'google.stats.retry')) : 'Last 28 days on Google')
                      : 'Last 28 days · ${count(v.totals.calls, 'call')}, ${count(v.totals.directions, 'direction')}',
                  style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  StatsRange _range = last28Days;

  bool get _custom => _range.start != null;

  /// Calendar range picker within Google's window: ~18 months back, ending 2 days ago.
  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final last = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 2));
    final picked = await showRangeCalendar(
      context,
      first: last.subtract(const Duration(days: 538)),
      last: last,
      initial: _custom ? DateTimeRange(start: _range.start!, end: _range.end!) : null,
      title: tr(ref, 'stats.rangeTitle'),
    );
    if (picked == null) return;
    if (identical(picked, RangeCalendar.cleared)) {
      setState(() => _range = last28Days);
      return;
    }
    if (picked.duration.inDays > 365) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ref, 'stats.pickLimit'))));
      return;
    }
    setState(() => _range = (days: picked.duration.inDays + 1, start: picked.start, end: picked.end));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(insightsProvider(_range));
    return Scaffold(
      appBar: AppBar(
        title: Text(trWatch(ref, 'nav.googleStats')),
        actions: [
          const MenuAction(),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReportScreen())),
            icon: const Icon(Icons.description_outlined, size: 20),
            label: Text(trWatch(ref, 'nav.reports')),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(insightsProvider(_range));
          try {
            await ref.read(insightsProvider(_range).future);
          } catch (_) {}
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
          children: [
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final d in const [7, 28, 90])
                SelectChip(label: trWatch(ref, 'stats.days', args: {'n': '$d'}), selected: !_custom && _range.days == d, onTap: () => setState(() => _range = (days: d, start: null, end: null))),
              Tooltip(
                message: trWatch(ref, 'stats.pickDates'),
                child: Material(
                  color: _custom ? AppColors.violet : Colors.white,
                  shape: CircleBorder(side: BorderSide(color: _custom ? AppColors.violet : AppColors.line)),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _pickCustom,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.calendar_month_rounded, size: 22, color: _custom ? Colors.white : AppColors.violet),
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
            ...async.when(
              loading: () => [const StatsSkeleton()],
              error: (e, _) => [
                EmptyState(icon: Icons.cloud_off_rounded, title: trWatch(ref, 'stats.loadError'), body: e is InsightsException ? e.message : 'Pull down to try again.'),
              ],
              data: (v) => _content(v),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(Insights v) {
    final t = v.totals;
    final p = v.previous;
    final tiles = [
      (Icons.call_outlined, trWatch(ref, 'report.kpi.calls'), t.calls, p.calls),
      (Icons.directions_outlined, trWatch(ref, 'report.kpi.directions'), t.directions, p.directions),
      (Icons.language_rounded, trWatch(ref, 'report.kpi.websiteClicks'), t.websiteClicks, p.websiteClicks),
      (Icons.chat_bubble_outline_rounded, trWatch(ref, 'report.perf.chats'), t.chats, p.chats),
    ];
    return [
      GradientCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_short(v.start)} – ${_short(v.end)}', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${t.views}', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(trWatch(ref, 'stats.peopleSaw'), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            ChangeBadge(now: t.views, before: p.views, onDark: true),
            const SizedBox(height: AppSpacing.md),
            HeroBars(
              semanticLabel: trWatch(ref, 'stats.chartLabel', args: {'from': _short(v.start), 'to': _short(v.end)}),
              points: [
                for (final d in v.daily)
                  ChartPoint(value: d.views, title: _day(d.date), lines: ['${d.views} profile view${d.views == 1 ? '' : 's'}', '${d.actions} action${d.actions == 1 ? '' : 's'}']),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              Expanded(child: _Split(label: trWatch(ref, 'report.perf.search'), value: t.searchViews)),
              Expanded(child: _Split(label: trWatch(ref, 'report.perf.maps'), value: t.mapsViews)),
            ]),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      SectionHeader(title: trWatch(ref, 'stats.whatTheyDid', args: {'n': '${t.actions}'})),
      const SizedBox(height: AppSpacing.sm),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: AppSpacing.gutter,
        crossAxisSpacing: AppSpacing.gutter,
        // Taller tiles when the phone's text size is turned up, so numbers and labels are never cut.
        childAspectRatio: 1.55 / math.max(1.0, MediaQuery.textScalerOf(context).scale(10) / 10),
        children: [
          for (final (icon, label, now, before) in tiles)
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(children: [Icon(icon, size: 20, color: AppColors.violet), const Spacer(), ChangeBadge(now: now, before: before)]),
                  Text('$now', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1)),
                  Text(label, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.gutter),
      AppCard(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(trWatch(ref, 'report.perf.actionsPerDay'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          Text(trWatch(ref, 'stats.actionsSub'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          const SizedBox(height: 16),
          if (v.daily.isNotEmpty)
            TrendArea(
              semanticLabel: trWatch(ref, 'stats.actionsAria'),
              firstLabel: _short(v.daily.first.date),
              lastLabel: _short(v.daily.last.date),
              points: [
                for (final d in v.daily) ChartPoint(value: d.actions, title: _day(d.date), lines: ['${d.actions} action${d.actions == 1 ? '' : 's'} on Google']),
              ],
            ),
        ]),
      ),
      const SizedBox(height: AppSpacing.lg),
      SectionHeader(title: trWatch(ref, 'kwa.title')),
      const SizedBox(height: AppSpacing.sm),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: v.keywords.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Text(trWatch(ref, 'stats.noSearches'), style: const TextStyle(color: AppColors.muted)),
              )
            : Column(children: [
                for (final (i, k) in v.keywords.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.search_rounded, color: AppColors.muted, size: 20),
                    title: Text(k.keyword, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                    trailing: Text(k.label, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.violet700)),
                  ),
                ],
              ]),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        trWatch(ref, 'stats.footer'),
        style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip),
      ),
      const SizedBox(height: AppSpacing.lg),
      const KeywordAdviceSection(),
    ];
  }
}

class _Split extends StatelessWidget {
  const _Split({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$value', style: const TextStyle(color: Colors.white, fontSize: AppFont.page, fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: AppFont.chip)),
      ]);
}
