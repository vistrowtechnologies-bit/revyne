import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/filter_chips.dart';
import 'package:revyne_app/core/widgets/kit/kit_option.dart';

void main() {
  const options = [
    KitOption<int>(1, "Review's language"),
    KitOption<int>(2, 'English'),
    KitOption<int>(3, 'Hindi'),
    KitOption<int>(4, 'More languages'),
  ];

  testWidgets('wrap: every chip is on screen at 360 dp, none hidden off the edge', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 640 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: FilterChips<int>(wrap: true, label: 'x', options: options, value: 1, onChanged: (_) {})))));
    for (final o in options) {
      final r = tester.getRect(find.text(o.label));
      expect(r.right, lessThanOrEqualTo(360), reason: '${o.label} must fit inside the screen width');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('default stays a sideways scroller', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: FilterChips<int>(label: 'x', options: options, value: 1, onChanged: (_) {}))));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });

  testWidgets('tapping a wrapped chip reports its value', (tester) async {
    int? picked;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: FilterChips<int>(wrap: true, label: 'x', options: options, value: 1, onChanged: (v) => picked = v))));
    await tester.tap(find.text('More languages'));
    expect(picked, 4);
  });
}
