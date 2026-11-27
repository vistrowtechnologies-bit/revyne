import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/theme/tokens.dart';
import 'package:revyne_app/features/home/next_post_card.dart';
import 'package:revyne_app/features/home/performance_card.dart';
import 'package:revyne_app/features/insights/insights_repository.dart';
import 'package:revyne_app/core/widgets/charts.dart';

Insights insights({int views = 120, int prevViews = 100, int days = 28}) =>
    Insights(
      days: days,
      start: DateTime(2026, 11, 1),
      end: DateTime(2026, 11, 28),
      totals: InsightTotals(
        searchViews: views - 20,
        mapsViews: 20,
        calls: 7,
        directions: 3,
        websiteClicks: 2,
      ),
      previous: InsightTotals(searchViews: prevViews, mapsViews: 0),
      daily: [
        for (var i = 0; i < 5; i++)
          InsightDay(DateTime(2026, 11, 1 + i), 10 + i, 1),
      ],
      keywords: const [],
    );

Widget host({
  required Future<Insights> Function(StatsRange) load,
  bool verified = true,
}) => ProviderScope(
  key: UniqueKey(),
  overrides: [insightsProvider.overrideWith((ref, range) => load(range))],
  child: MaterialApp(
    home: Scaffold(
      // Mimics the Home gate: the card is only built for a linked profile.
      body: ListView(children: [if (verified) const GooglePerformanceCard()]),
    ),
  ),
);

void main() {
  test('change label: up, down, previous zero', () {
    expect(performanceChangeLabel(120, 100), '▲ 20%');
    expect(performanceChangeLabel(80, 100), '▼ 20%');
    expect(performanceChangeLabel(50, 0), isNull);
    expect(performanceChangeLabel(0, 0), isNull);
  });

  test('ranges are 7 / 28 / 90 and 28 is last28Days', () {
    expect([for (final o in performanceRanges) o.value], [7, 28, 90]);
    expect(performanceRange(28), last28Days);
  });

  testWidgets('shows views, change up in green, chart and totals', (
    tester,
  ) async {
    await tester.pumpWidget(host(load: (_) async => insights()));
    await tester.pumpAndSettle();
    expect(find.text('Google performance'.toUpperCase()), findsOneWidget);
    expect(find.text('Full stats'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    final up = tester.widget<Text>(find.text('▲ 20%'));
    expect(up.style!.color, AppColors.success);
    expect(find.byType(TrendArea), findsOneWidget);
    expect(find.textContaining('7 calls', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('3 directions', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('2 website clicks', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Last 28 days'), findsOneWidget);
  });

  testWidgets('down is red; previous zero shows no change number', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(load: (_) async => insights(views: 80, prevViews: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('▼ 20%')).style!.color,
      AppColors.danger,
    );

    await tester.pumpWidget(
      host(load: (_) async => insights(views: 80, prevViews: 0)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('▲'), findsNothing);
    expect(find.textContaining('▼'), findsNothing);
    expect(find.text('80'), findsOneWidget);
  });

  testWidgets('only 28 days is fetched until the owner picks another range', (
    tester,
  ) async {
    final asked = <int>[];
    await tester.pumpWidget(
      host(
        load: (r) async {
          asked.add(r.days);
          return insights(views: r.days * 10, days: r.days);
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(asked, [28]);

    await tester.tap(find.text('Last 28 days'));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Last 90 days'), findsOneWidget);
    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(asked, [28, 7]);
    expect(find.text('70'), findsOneWidget);

    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 90 days'));
    await tester.pumpAndSettle();
    expect(asked, [28, 7, 90]);
    expect(find.text('900'), findsOneWidget);
  });

  testWidgets('loading shows a skeleton and a dash, never a zero', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        load: (_) =>
            Future<Insights>.delayed(const Duration(seconds: 5), insights),
      ),
    );
    await tester.pump();
    expect(find.text('–'), findsOneWidget);
    expect(find.text('0'), findsNothing);
    expect(find.bySemanticsLabel('Checking Google stats…'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('error says so and Try again reloads that range', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        load: (_) async {
          calls++;
          if (calls == 1) throw const InsightsException('nope');
          return insights();
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load Google stats."), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.byType(TrendArea), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('120'), findsOneWidget);
    expect(find.text("Couldn't load Google stats."), findsNothing);
  });

  testWidgets('not linked: the gate builds neither card', (tester) async {
    await tester.pumpWidget(
      host(load: (_) async => insights(), verified: false),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GooglePerformanceCard), findsNothing);
    expect(find.byType(NextPostCard), findsNothing);
    expect(find.text('Google performance'.toUpperCase()), findsNothing);
  });
}
