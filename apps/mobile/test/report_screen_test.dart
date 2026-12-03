import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/reports/report_repository.dart';
import 'package:revyne_app/features/reports/report_screen.dart';
import 'package:revyne_app/core/widgets/skeleton.dart';

import 'report_test.dart' show sample;

Future<void> _pump(WidgetTester t, {Size size = const Size(360, 800), Future<MonthlyReport> Function(DateTime)? load}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      monthlyReportProvider.overrideWith((ref, m) => load != null ? load(m) : Future.value(MonthlyReport.fromJson(sample))),
    ],
    child: const MaterialApp(home: ReportScreen()),
  ));
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets('opens on Performance with the Google cards only', (t) async {
    await _pump(t);
    expect(find.text('On Google'), findsOneWidget);
    expect(find.text('people saw your profile'), findsOneWidget);
    expect(find.text('Reviews'), findsNothing);
    expect(find.byKey(const Key('report-pdf')), findsOneWidget);
    expect(find.byTooltip('Previous month'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Where they found you'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Where they found you'), findsOneWidget);
  });

  testWidgets('Growth tab shows reviews, review page and posts', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const Key('report-tab-growth')));
    await t.pumpAndSettle();
    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text('Your RevYne review page'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Posts'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Posts'), findsOneWidget);
    expect(find.text('On Google'), findsNothing);
    await t.tap(find.byKey(const Key('report-tab-performance')));
    await t.pumpAndSettle();
    expect(find.text('On Google'), findsOneWidget);
  });

  testWidgets('selected tab survives a month change', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const Key('report-tab-growth')));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Previous month'));
    await t.pump();
    await t.pump();
    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text('On Google'), findsNothing);
  });

  testWidgets('empty data shows an honest empty state on each tab', (t) async {
    await _pump(t, load: (m) async => MonthlyReport(month: _m, businessName: 'X', complete: true));
    expect(find.text('No Google numbers yet'), findsOneWidget);
    await t.tap(find.byKey(const Key('report-tab-growth')));
    await t.pumpAndSettle();
    expect(find.text('No growth numbers yet'), findsOneWidget);
  });

  testWidgets('error state shows with the picker, tabs and a disabled PDF button', (t) async {
    await _pump(t, load: (m) async => throw Exception('x'));
    expect(find.text("Couldn't load the report"), findsOneWidget);
    expect(find.byKey(const Key('report-tab-growth')), findsOneWidget);
    expect(t.widget<IconButton>(find.byKey(const Key('report-pdf'))).onPressed, isNull);
  });

  testWidgets('loading state shows the skeleton', (t) async {
    final never = Completer<MonthlyReport>();
    await _pump(t, load: (m) => never.future);
    expect(find.byType(StatsSkeleton), findsOneWidget);
  });

  for (final size in [const Size(360, 800), const Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      await _pump(t, size: size);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const Key('report-tab-growth')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}

final _m = DateTime(2026, 10, 1);
