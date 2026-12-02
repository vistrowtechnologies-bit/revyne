import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/reports/report_repository.dart';
import 'package:revyne_app/features/reports/report_screen.dart';

import 'report_test.dart' show sample;

Future<void> _pump(WidgetTester t, ReportSharer sharer, {Map<String, dynamic>? json}) async {
  t.view.physicalSize = const Size(720, 1600);
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [
      monthlyReportProvider.overrideWith((ref, m) => Future.value(MonthlyReport.fromJson(json ?? sample))),
      reportSharerProvider.overrideWithValue(sharer),
    ],
    child: const MaterialApp(home: ReportScreen()),
  ));
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets('a failing share shows a message instead of an unhandled error and resets the button', (t) async {
    await _pump(t, (Uint8List b, String f) async => throw Exception('no share sheet'));
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('report-pdf')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await t.pump();
    expect(find.text('Could not share the report. Please try again.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(t.widget<IconButton>(find.byKey(const Key('report-pdf'))).onPressed, isNotNull);
  });

  testWidgets('a working share passes a PDF and a file name, with no message', (t) async {
    String? name;
    int? size;
    await _pump(t, (b, f) async {
      name = f;
      size = b.length;
    });
    await t.runAsync(() async {
      await t.tap(find.byKey(const Key('report-pdf')));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await t.pump();
    expect(name, endsWith('.pdf'));
    expect(size, greaterThan(100));
    expect(find.text('Could not share the report. Please try again.'), findsNothing);
  });

  testWidgets('the average rating this month is shown to one decimal', (t) async {
    final json = {
      ...sample,
      'reviews': {'received': 3, 'averageRating': 14 / 3, 'replied': 1, 'byStars': []},
    };
    await _pump(t, (b, f) async {}, json: json);
    await t.tap(find.byKey(const Key('report-tab-growth')));
    await t.pumpAndSettle();
    expect(find.text('4.7 ★'), findsOneWidget);
    expect(find.textContaining('4.666'), findsNothing);
  });
}
