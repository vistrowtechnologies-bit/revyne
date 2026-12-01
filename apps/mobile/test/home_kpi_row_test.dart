import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/home/dashboard.dart';
import 'package:revyne_app/features/home/home_sections.dart';

void main() {
  testWidgets('KPI cards are one scrolling row of equal-height cards with the next one peeking in', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(home: Scaffold(body: Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: PageKpis(stats: DashboardStats(unreadFeedback: 2))))),
    ));
    await tester.pump(const Duration(seconds: 2));
    final row = find.byKey(const ValueKey('kpi-row'));
    expect(row, findsOneWidget);
    expect(tester.widget<SingleChildScrollView>(row).scrollDirection, Axis.horizontal);
    expect(find.text('Review page visits'), findsOneWidget);
    final first = tester.getRect(find.ancestor(of: find.text('Review page visits'), matching: find.byType(SizedBox)).first);
    expect(first.width, 150);
    expect(first.left, 16);
    // Third card starts before the right edge (a hint of it shows), fourth is further out.
    expect(tester.getTopLeft(find.text('Average rating')).dx, lessThan(360));
    expect(tester.getTopLeft(find.text('Unread messages')).dx, greaterThan(360));
    // Equal heights.
    final h = [for (final t in ['Review page visits', 'Went to Google', 'Average rating']) tester.getSize(find.ancestor(of: find.text(t), matching: find.byType(SizedBox)).first).height];
    expect(h.toSet().length, 1);
    // Scrolls to reveal the last card.
    await tester.drag(row, const Offset(-400, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Unread messages')).dx, lessThan(360));
  });

  testWidgets('inside a scrolling list (as on Home) the row does not break what is below it', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: EdgeInsets.symmetric(horizontal: 16),
            children: [
              PageKpis(stats: DashboardStats(unreadFeedback: 2)),
              SizedBox(height: 20),
              Text('below the KPI row'),
            ],
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('below the KPI row'), findsOneWidget);
    final rowBottom = tester.getBottomLeft(find.byKey(const ValueKey('kpi-row'))).dy;
    final below = tester.getTopLeft(find.text('below the KPI row')).dy;
    expect(below, greaterThan(rowBottom));
    expect(below, lessThan(800));
  });
}
