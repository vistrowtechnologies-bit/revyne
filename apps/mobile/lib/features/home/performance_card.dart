// Home "Google performance" card (linked profiles only): profile views for a
// chosen range, change vs the previous period, a per-day chart and the
// calls / directions / website-click totals. Last 28 days is the default; 7 and
// 90 are fetched from Google only when the owner picks them.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/kit/date_filter.dart';
import '../../core/widgets/kit/kit_option.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/format.dart';
import '../../core/widgets/ui.dart';
import '../insights/insights_repository.dart';
import '../insights/insights_screen.dart';
import 'home_i18n.dart';
import 'home_sections.dart';

/// The ranges offered on the card, in the order shown.
const performanceRanges = <KitOption<int>>[
  KitOption(7, 'Last 7 days'),
  KitOption(28, 'Last 28 days'),
  KitOption(90, 'Last 90 days'),
];

/// The provider key for "last [days] days" (equal records share one provider).
StatsRange performanceRange(int days) => (days: days, start: null, end: null);

/// Change vs the previous period as text like "▲ 12%" or "▼ 5%", or null when
/// there is nothing to compare against (previous period is 0).
String? performanceChangeLabel(int now, int before) {
  final pct = percentChange(now, before);
  if (pct == null) return null;
  return '${pct >= 0 ? '▲' : '▼'} ${pct.abs()}%';
}

String _rangeName(WidgetRef ref, int days) {
  for (final o in performanceRanges) {
    if (o.value == days) return trWatch(ref, 'home.range.$days').toLowerCase();
  }
  return 'last $days days';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _short(DateTime d) => '${d.day} ${_months[d.month - 1]}';

class GooglePerformanceCard extends ConsumerStatefulWidget {
  const GooglePerformanceCard({super.key});

  @override
  ConsumerState<GooglePerformanceCard> createState() => _GooglePerformanceCardState();
}

class _GooglePerformanceCardState extends ConsumerState<GooglePerformanceCard> {
  int _days = 28;

  @override
  Widget build(BuildContext context) {
    final range = _days == 28 ? last28Days : performanceRange(_days);
    final async = ref.watch(insightsProvider(range));
    final v = async.value;
    final change = v == null ? null : performanceChangeLabel(v.totals.views, v.previous.views);
    final up = v != null && v.totals.views >= v.previous.views;

    return HomeSection(
      title: trWatch(ref, 'home.perf.title'),
      action: trWatch(ref, 'home.perf.fullStats'),
      onAction: () => pushScreen(context, const InsightsScreen()),
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(trWatch(ref, 'home.kpi.profileViews'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 8,
                        children: [
                          Text(v == null ? '–' : groupIndian(v.totals.views), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.15, color: AppColors.ink)),
                          if (change != null)
                            Semantics(
                              label: '${up ? 'Up' : 'Down'} ${percentChange(v!.totals.views, v.previous.views)!.abs()} percent on the previous period',
                              excludeSemantics: true,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(change, style: TextStyle(color: up ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                DateFilter<int>(options: [for (final o in performanceRanges) KitOption(o.value, trWatch(ref, 'home.range.${o.value}'))], value: _days, onChanged: (d) => setState(() => _days = d)),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (v != null) ..._data(v) else if (async.hasError) _error(range) else _loading(),
            const SizedBox(height: AppSpacing.sm),
            Text(
              trWatch(ref, 'home.perf.trust'),
              style: const TextStyle(color: AppColors.muted, fontSize: AppFont.caption),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loading() => const SkeletonPulse(label: 'Checking Google stats…', child: Sk(height: 160, radius: 12));

  Widget _error(StatsRange range) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(trWatch(ref, 'home.perf.error'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: TextButton(onPressed: () => ref.invalidate(insightsProvider(range)), child: Text(trWatch(ref, 'common.tryAgain'))),
            ),
          ],
        ),
      );

  List<Widget> _data(Insights v) {
    final t = v.totals;
    return [
      if (v.daily.length >= 2)
        TrendArea(
          height: 160,
          semanticLabel: trWatch(ref, 'home.perf.chartLabel', args: {'range': _rangeName(ref, _days)}),
          firstLabel: _short(v.daily.first.date),
          lastLabel: _short(v.daily.last.date),
          points: [
            for (final d in v.daily)
              ChartPoint(value: d.views, title: _short(d.date), lines: [trPluralWatch(ref, 'home.perf.viewsOnGoogle', d.views)]),
          ],
        )
      else
        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No daily numbers for this range yet.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
      const SizedBox(height: AppSpacing.gutter),
      Semantics(
        container: true,
        label: '${trPluralWatch(ref, 'home.kpi.call', t.calls)}, ${trPluralWatch(ref, 'home.kpi.direction', t.directions)}, ${groupIndian(t.websiteClicks)} ${trWatch(ref, 'home.perf.websiteClick.${t.websiteClicks == 1 ? 'one' : 'other'}')}',
        excludeSemantics: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _total(t.calls, 'home.perf.call'),
            _total(t.directions, 'home.perf.direction'),
            _total(t.websiteClicks, 'home.perf.websiteClick'),
          ],
        ),
      ),
    ];
  }

  Widget _total(int n, String keyBase) => Text.rich(
        TextSpan(children: [
          TextSpan(text: groupIndian(n), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
          TextSpan(text: ' ${trWatch(ref, '$keyBase.${n == 1 ? 'one' : 'other'}')}'),
        ]),
        style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip),
      );
}
