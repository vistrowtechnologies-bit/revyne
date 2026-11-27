import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/kit.dart';

void main() {
  const opts = [KitOption('7', 'Last 7 days'), KitOption('30', 'Last 30 days'), KitOption('all', 'All time')];

  Widget host(String value, ValueChanged<String> on) => MaterialApp(
        home: Scaffold(body: Align(alignment: Alignment.topRight, child: DateFilter<String>(options: opts, value: value, onChanged: on))),
      );

  testWidgets('shows the current label with a semantics label', (tester) async {
    final h = tester.ensureSemantics();
    await tester.pumpWidget(host('30', (_) {}));
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.bySemanticsLabel('Date filter: Last 30 days'), findsOneWidget);
    expect(find.text('All time'), findsNothing);
    h.dispose();
  });

  testWidgets('opens titled menu; picking closes it and applies', (tester) async {
    String? got;
    await tester.pumpWidget(host('30', (v) => got = v));
    await tester.tap(find.text('Last 30 days'));
    await tester.pumpAndSettle();
    expect(find.text('Date filter'), findsOneWidget);
    expect(find.text('All time'), findsOneWidget);
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(got, 'all');
    expect(find.text('Date filter'), findsNothing);
  });

  testWidgets('tap outside closes without applying', (tester) async {
    String? got;
    await tester.pumpWidget(host('30', (v) => got = v));
    await tester.tap(find.text('Last 30 days'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 400));
    await tester.pumpAndSettle();
    expect(find.text('Date filter'), findsNothing);
    expect(got, isNull);
  });

  testWidgets('back closes the menu', (tester) async {
    await tester.pumpWidget(host('30', (_) {}));
    await tester.tap(find.text('Last 30 days'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Date filter'), findsNothing);
  });

  testWidgets('shows the calendar icon by default and a custom icon when given', (tester) async {
    await tester.pumpWidget(host('30', (_) {}));
    expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsNothing);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: DateFilter<String>(icon: Icons.star_rounded, options: opts, value: '30', onChanged: (_) {})),
    ));
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    expect(find.byIcon(Icons.calendar_month_outlined), findsNothing);
  });
}
