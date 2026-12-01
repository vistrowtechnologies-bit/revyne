import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/home/dashboard.dart';
import 'package:revyne_app/features/home/home_sections.dart';
import 'package:revyne_app/features/home/performance_card.dart';
import 'package:revyne_app/features/insights/insights_repository.dart';

void main() {
  testWidgets('KPI figure is 30 sp, weight 800, and fits at 360x800', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: Scaffold(body: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: PageKpis(stats: DashboardStats(unreadFeedback: 2))))),
    ));
    await tester.pump(const Duration(seconds: 2));
    final style = DefaultTextStyle.of(tester.element(find.text('2').first)).style;
    expect(style.fontSize, 30);
    expect(style.fontWeight, FontWeight.w800);
    expect(find.text('Unread messages'), findsOneWidget); // the small grey label under the number
    expect(tester.takeException(), isNull);
  });

  testWidgets('performance card carries the trust line', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [insightsProvider.overrideWith((ref, range) async => throw Exception('offline'))],
      child: MaterialApp(home: Scaffold(body: ListView(children: const [GooglePerformanceCard()]))),
    ));
    await tester.pump();
    await tester.pump();
    final line = find.text('From your Google profile. Numbers run 2 to 3 days behind.');
    expect(line, findsOneWidget);
    expect(tester.widget<Text>(line).style!.fontSize, 11);
  });
}
