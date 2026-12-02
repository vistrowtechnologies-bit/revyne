import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../shell/app_header.dart' show MenuAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../insights/insights_repository.dart';
import '../insights/insights_screen.dart' show ChangeBadge;
import 'report_kpis.dart';
import 'report_pdf.dart';
import 'report_repository.dart';
import '../../core/widgets/skeleton.dart';

/// Shares the report PDF. Swappable so tests need no share sheet.
typedef ReportSharer = Future<void> Function(Uint8List bytes, String filename);

final reportSharerProvider = Provider<ReportSharer>((ref) => (bytes, filename) => Printing.sharePdf(bytes: bytes, filename: filename));

/// Monthly report: Google stats, reviews, RevYne review page, posts, searches.
/// Opens on last month (the latest complete one); share as PDF.
class ReportScreen extends ConsumerStatefulWidget {
  const ReportScreen({super.key});

  @override
  ConsumerState<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends ConsumerState<ReportScreen> {
  late DateTime _month = () {
    final now = DateTime.now();
    return DateTime(now.year, now.month - 1, 1);
  }();
  bool _sharing = false;
  _ReportTab _tab = _ReportTab.performance;

  DateTime get _thisMonth => DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime get _oldest => DateTime(_thisMonth.year, _thisMonth.month - 17, 1);

  void _shift(int by) => setState(() => _month = DateTime(_month.year, _month.month + by, 1));

  Future<void> _share(MonthlyReport r) async {
    setState(() => _sharing = true);
    try {
      final bytes = await buildReportPdf(r);
      final slug = r.businessName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
      await ref.read(reportSharerProvider)(bytes, '$slug-${r.month.year}-${r.month.month.toString().padLeft(2, '0')}.pdf');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not share the report. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(monthlyReportProvider(_month));
    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'home.monthlyReport')), actions: [
        IconButton(
          key: const Key('report-pdf'),
          tooltip: 'Share as PDF',
          onPressed: async.value == null || _sharing ? null : () => _share(async.value!),
          icon: _sharing
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.picture_as_pdf_outlined),
        ),
        const MenuAction(),
      ]),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(monthlyReportProvider(_month));
          try {
            await ref.read(monthlyReportProvider(_month).future);
          } catch (_) {}
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
          children: [
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(children: [
                IconButton(
                  tooltip: trWatch(ref, 'report.prevMonth'),
                  onPressed: _month.isAfter(_oldest) ? () => _shift(-1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(children: [
                    Text(monthLabel(_month), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
                    if (_month == _thisMonth) Text(trWatch(ref, 'report.soFar'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                  ]),
                ),
                IconButton(
                  tooltip: trWatch(ref, 'report.nextMonth'),
                  onPressed: _month.isBefore(_thisMonth) ? () => _shift(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ]),
            ),
            if (async.value != null && reportHasKpis(async.value!)) ...[
              const SizedBox(height: AppSpacing.sm),
              ReportKpiRow(report: async.value!),
            ],
            const SizedBox(height: AppSpacing.sm),
            _tabs(),
            const SizedBox(height: AppSpacing.md),
            ...async.when(
              loading: () => [const StatsSkeleton()],
              error: (e, _) => [EmptyState(icon: Icons.cloud_off_rounded, title: "Couldn't load the report", body: e is InsightsException ? e.message : 'Pull down to try again.')],
              data: (r) => _content(r),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget segment(_ReportTab t, IconData icon, String label) {
      final selected = t == _tab;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: Key('report-tab-${t.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _tab = t),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.chip),
                boxShadow: selected ? AppShadows.card : null,
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 17, color: selected ? AppColors.violet : AppColors.muted),
                const SizedBox(width: 6),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body, color: selected ? AppColors.violet : AppColors.muted))),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.violet100, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Row(children: [
        segment(_ReportTab.growth, Icons.trending_up_rounded, trWatch(ref, 'report.tab.growth')),
        segment(_ReportTab.performance, Icons.bar_chart_rounded, trWatch(ref, 'report.tab.performance')),
      ]),
    );
  }

  List<Widget> _content(MonthlyReport r) {
    final g = r.google;
    final pg = r.previousGoogle;

    Widget stat(String label, String value, {int? now, int? before}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body, fontWeight: FontWeight.w600))),
            if (now != null && before != null) ...[ChangeBadge(now: now, before: before), const SizedBox(width: 8)],
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          ]),
        );

    Widget card(String title, IconData icon, List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.gutter),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, size: 20, color: AppColors.violet),
                const SizedBox(width: 8),
                Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
              ]),
              const SizedBox(height: 6),
              ...rows,
            ]),
          ),
        );

    final hasGrowth = r.reviews != null || r.pageVisits != null || r.postsPublished != null;
    final hasPerformance = g != null || r.searches.isNotEmpty;

    if (_tab == _ReportTab.growth) {
      return [
      if (r.reviews != null)
        card(trWatch(ref, 'report.growth.reviews'), Icons.star_rounded, [
          stat(trWatch(ref, 'report.kpi.newReviews'), '${r.reviews!.received}'),
          if (r.reviews!.averageRating != null) stat('Average rating this month', '${r.reviews!.averageRating!.toStringAsFixed(1)} ★'),
          stat(trWatch(ref, 'report.kpi.replied'), trWatch(ref, 'report.kpi.repliedOf', args: {'replied': '${r.reviews!.replied}', 'received': '${r.reviews!.received}'})),
          if (r.ratingAverage != null) stat('Overall rating now', '${r.ratingAverage!.toStringAsFixed(1)} ★ · ${r.ratingTotal}'),
        ]),
      if (r.pageVisits != null)
        card(trWatch(ref, 'report.growth.page'), Icons.qr_code_2_rounded, [
          stat('Opened your review link', '${r.pageVisits}'),
          stat(trWatch(ref, 'report.growth.wentOn'), '${r.wentToGoogle}'),
          stat('Private messages to you', '${r.privateMessages}'),
        ]),
      if (r.postsPublished != null)
        card(trWatch(ref, 'report.growth.posts'), Icons.campaign_outlined, [
          stat(trWatch(ref, 'report.growth.published'), '${r.postsPublished}'),
          if (r.offers + r.events > 0) stat('${trWatch(ref, 'report.growth.offers')} · ${trWatch(ref, 'report.growth.events')}', '${r.offers} · ${r.events}'),
        ]),
        if (!hasGrowth)
          EmptyState(icon: Icons.trending_up_rounded, title: trWatch(ref, 'report.growth.none.title'), body: 'Reviews, replies and posts for this month will show here.'),
      ];
    }

    return [
      if (g != null)
        GradientCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(trWatch(ref, 'nav.onGoogle'), style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${g.views}', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(trWatch(ref, 'stats.peopleSaw'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
              )),
            ]),
            if (pg != null) ...[const SizedBox(height: 4), ChangeBadge(now: g.views, before: pg.views, onDark: true)],
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              for (final (label, value) in [(trWatch(ref, 'report.kpi.calls'), g.calls), (trWatch(ref, 'report.kpi.directions'), g.directions), (trWatch(ref, 'google.contact.website'), g.websiteClicks)])
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$value', style: const TextStyle(color: Colors.white, fontSize: AppFont.page, fontWeight: FontWeight.w800)),
                    Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: AppFont.chip)),
                  ]),
                ),
            ]),
          ]),
        ),
      if (g != null) const SizedBox(height: AppSpacing.gutter),
      if (g != null) ReportCompareChart(now: g, before: pg),
      if (g != null) const SizedBox(height: AppSpacing.gutter),
      if (g != null)
        card(trWatch(ref, 'report.perf.found'), Icons.travel_explore_rounded, [
          stat(trWatch(ref, 'report.perf.search'), '${g.searchViews}', now: g.searchViews, before: pg?.searchViews),
          stat(trWatch(ref, 'report.perf.maps'), '${g.mapsViews}', now: g.mapsViews, before: pg?.mapsViews),
          stat(trWatch(ref, 'report.perf.chats'), '${g.chats}'),
        ]),
      if (r.searches.isNotEmpty)
        card(trWatch(ref, 'report.perf.top'), Icons.search_rounded, [for (final k in r.searches) stat(k.keyword, k.label)]),
      if (!hasPerformance)
        EmptyState(icon: Icons.insert_chart_outlined_rounded, title: trWatch(ref, 'report.perf.none.title'), body: 'Google stats for this month will show here.'),
      const SizedBox(height: AppSpacing.sm),
      Text(
        r.statsThrough == null
            ? trWatch(ref, 'report.statsNone')
            : '${trWatch(ref, 'report.statsThrough', args: {'day': '${r.statsThrough!.day}', 'month': monthNames[r.statsThrough!.month - 1]})}${r.complete ? '' : ' ${trWatch(ref, 'report.statsAfter')}'}',
        style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip),
      ),
    ];
  }
}

enum _ReportTab { growth, performance }
