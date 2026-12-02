import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/insights/insights_repository.dart';
import 'package:revyne_app/features/reports/report_kpis.dart';
import 'package:revyne_app/features/reports/report_repository.dart';
import 'package:revyne_app/features/reports/report_screen.dart';

import 'report_test.dart' show sample;

Future<void> _pump(WidgetTester t, MonthlyReport r, {Size size = const Size(360, 800)}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [monthlyReportProvider.overrideWith((ref, m) => Future.value(r))],
    child: const MaterialApp(home: ReportScreen()),
  ));
  await t.pump();
  await t.pump();
}

Widget _host(Widget w) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: w))));

void main() {
  testWidgets('KPI row shows the six figures from the sample report', (t) async {
    await _pump(t, MonthlyReport.fromJson(sample));
    final row = find.byKey(const ValueKey('report-kpi-row'));
    expect(row, findsOneWidget);
    for (final label in ['Profile views', 'Calls', 'Directions', 'Website visits', 'New Google reviews', 'Average rating']) {
      expect(find.descendant(of: row, matching: find.text(label)), findsOneWidget, reason: label);
    }
    expect(find.descendant(of: row, matching: find.text('52')), findsOneWidget); // 20 + 32
    expect(find.descendant(of: row, matching: find.text('41')), findsOneWidget); // directions
    expect(find.descendant(of: row, matching: find.text('5.0')), findsOneWidget);
    // views 52 vs 49 -> up 6%; calls 0 vs 1 -> down 100%; directions 41 vs 48 -> down 15%; website has no previous value
    expect(find.descendant(of: row, matching: find.text('▲ 6%')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('▼ 100%')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('▼ 15%')), findsOneWidget);
    expect(find.byKey(const Key('report-pdf')), findsOneWidget);
  });

  testWidgets('KPI row shows dashes and no change badge without Google data', (t) async {
    final r = MonthlyReport(month: DateTime(2026, 10, 1), businessName: 'X', complete: true, reviews: const ReviewSummary(received: 0, replied: 0));
    await _pump(t, r);
    final row = find.byKey(const ValueKey('report-kpi-row'));
    expect(find.descendant(of: row, matching: find.text('–')), findsNWidgets(5));
    expect(find.descendant(of: row, matching: find.textContaining('%')), findsNothing);
    expect(find.text('No new ratings'), findsOneWidget);
  });

  testWidgets('no KPI row or chart when the report is empty', (t) async {
    await _pump(t, MonthlyReport(month: DateTime(2026, 10, 1), businessName: 'X', complete: true));
    expect(find.byKey(const ValueKey('report-kpi-row')), findsNothing);
    expect(find.byKey(const ValueKey('report-compare-chart')), findsNothing);
    expect(find.text('No Google numbers yet'), findsOneWidget);
  });

  testWidgets('chart is on Performance only and draws both months', (t) async {
    await _pump(t, MonthlyReport.fromJson(sample));
    expect(find.byKey(const ValueKey('report-compare-chart')), findsOneWidget);
    expect(find.text('Last month'), findsOneWidget);
    await t.tap(find.byKey(const Key('report-tab-growth')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('report-compare-chart')), findsNothing);
    expect(find.byKey(const ValueKey('report-kpi-row')), findsOneWidget);
  });

  testWidgets('chart copes with no previous month', (t) async {
    await t.pumpWidget(ProviderScope(child: _host(const ReportCompareChart(now: InsightTotals(searchViews: 5, mapsViews: 5, calls: 2)))));
    expect(t.takeException(), isNull);
    expect(find.text("Last month isn't available."), findsOneWidget);
    expect(find.text('Last month'), findsNothing);
    expect(find.text('10'), findsOneWidget);
  });

  testWidgets('chart shows an honest empty message when every total is zero', (t) async {
    await t.pumpWidget(ProviderScope(child: _host(const ReportCompareChart(now: InsightTotals(), before: InsightTotals()))));
    expect(find.text('Nothing to chart yet this month.'), findsOneWidget);
  });

  for (final size in [const Size(360, 800), const Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      await _pump(t, MonthlyReport.fromJson(sample), size: size);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('report-tab-growth')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
