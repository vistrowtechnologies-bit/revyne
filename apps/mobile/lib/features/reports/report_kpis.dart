import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../insights/insights_repository.dart';
import '../insights/insights_screen.dart' show ChangeBadge;
import 'report_repository.dart';

/// True when the report has any month-summary number worth a KPI row.
bool reportHasKpis(MonthlyReport r) => r.google != null || r.reviews != null;

/// The month at a glance: one row of cards that scrolls sideways (same card
/// style and 150 dp width as Home's KPI row). Changes against the previous
/// month show only where the report carries a previous value.
class ReportKpiRow extends ConsumerWidget {
  const ReportKpiRow({super.key, required this.report});
  final MonthlyReport report;

  static const double cardWidth = 150;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = report.google;
    final pg = report.previousGoogle;
    final rv = report.reviews;
    Widget? badge(int? now, int? before) => now != null && before != null ? ChangeBadge(now: now, before: before) : null;
    final tiles = <Widget>[
      _ReportKpi(
        icon: Icons.visibility_outlined,
        label: 'Profile views',
        value: g?.views,
        sub: 'People who saw your profile',
        badge: badge(g?.views, pg?.views),
      ),
      _ReportKpi(icon: Icons.call_outlined, label: trWatch(ref, 'report.kpi.calls'), value: g?.calls, sub: 'From your Google profile', badge: badge(g?.calls, pg?.calls)),
      _ReportKpi(icon: Icons.directions_outlined, label: trWatch(ref, 'report.kpi.directions'), value: g?.directions, sub: 'Asked for directions', badge: badge(g?.directions, pg?.directions)),
      _ReportKpi(icon: Icons.language_rounded, label: 'Website visits', value: g?.websiteClicks, sub: 'Clicks to your website', badge: badge(g?.websiteClicks, pg?.websiteClicks)),
      _ReportKpi(icon: Icons.rate_review_outlined, label: trWatch(ref, 'report.kpi.newReviews'), value: rv?.received, sub: rv == null ? null : 'This month'),
      _ReportKpi(
        icon: Icons.star_rounded,
        label: trWatch(ref, 'home.kpi.avgRating'),
        text: rv?.averageRating == null ? null : rv!.averageRating!.toStringAsFixed(1),
        sub: rv?.averageRating == null ? 'No new ratings' : trWatch(ref, rv!.received == 1 ? 'common.review.one' : 'common.review.other', args: {'n': '${rv.received}'}),
      ),
    ];
    return SingleChildScrollView(
      key: const ValueKey('report-kpi-row'),
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              SizedBox(width: cardWidth, child: tiles[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportKpi extends StatelessWidget {
  const _ReportKpi({required this.icon, required this.label, this.value, this.text, this.sub, this.badge});
  final IconData icon;
  final String label;
  final int? value;
  final String? text; // overrides value (e.g. a rating)
  final String? sub;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final figure = text ?? (value == null ? '–' : groupIndian(value!));
    final isRating = icon == Icons.star_rounded && text != null;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon, size: 36),
          const SizedBox(height: 12),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(figure, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.1, color: value == null && text == null ? AppColors.muted : AppColors.ink)),
              if (isRating) const Text('★', style: TextStyle(fontSize: AppFont.section, color: AppColors.star)),
              ?badge,
            ],
          ),
          const SizedBox(height: 4),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600)),
          Text(sub ?? ' ', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
        ],
      ),
    );
  }
}

/// Performance tab: this month against last month for the four Google
/// totals the report carries (it has no daily series, so no range filter).
/// With no previous month, only this month's bars are drawn.
class ReportCompareChart extends ConsumerWidget {
  const ReportCompareChart({super.key, required this.now, this.before});
  final InsightTotals now;
  final InsightTotals? before;

  static const double _plotHeight = 120;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = <(String, int, int?)>[
      ('Views', now.views, before?.views),
      (trWatch(ref, 'report.kpi.calls'), now.calls, before?.calls),
      (trWatch(ref, 'report.kpi.directions'), now.directions, before?.directions),
      (trWatch(ref, 'google.contact.website'), now.websiteClicks, before?.websiteClicks),
    ];
    var top = 0;
    for (final r in rows) {
      if (r.$2 > top) top = r.$2;
      if ((r.$3 ?? 0) > top) top = r.$3!;
    }
    final empty = top == 0;
    double h(int v) => empty ? 0 : (v / top * _plotHeight).clamp(v > 0 ? 3.0 : 0.0, _plotHeight);

    Widget bar(int? v, Color c) => Container(
          width: 18,
          height: v == null ? 0 : h(v),
          decoration: BoxDecoration(color: c, borderRadius: const BorderRadius.vertical(top: Radius.circular(5))),
        );

    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        key: const ValueKey('report-compare-chart'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.bar_chart_rounded, size: 20, color: AppColors.violet),
            const SizedBox(width: 8),
            const Expanded(child: Text('This month and last month', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
          ]),
          const SizedBox(height: 10),
          if (empty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: Text('Nothing to chart yet this month.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.body))),
            )
          else
            Semantics(
              label: 'Bar chart of views, calls, directions and website visits, this month${before == null ? '' : ' and last month'}',
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final r in rows)
                    Expanded(
                      child: Column(children: [
                        SizedBox(
                          height: 18,
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(groupIndian(r.$2), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.chip))),
                        ),
                        SizedBox(
                          height: _plotHeight,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (before != null) ...[bar(r.$3, AppColors.violet100), const SizedBox(width: 4)],
                              bar(r.$2, AppColors.violet),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(r.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 4, children: [
            _legend(AppColors.violet, 'This month'),
            if (before != null) _legend(AppColors.violet100, 'Last month') else const Text("Last month isn't available.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          ]),
        ],
      ),
    );
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
      ]);
}
