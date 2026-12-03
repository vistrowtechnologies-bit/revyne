import 'dart:ui' show Tristate, CheckedState;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/kit.dart';

void main() {
  const opts = [KitOption('a', 'All'), KitOption('b', 'Unanswered'), KitOption('c', 'Replied')];

  Widget host(String value, ValueChanged<String> on, {double width = 400}) => MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: width, child: FilterChips<String>(label: 'Filter', options: opts, value: value, onChanged: on)))),
      );

  testWidgets('selected chip is filled, tapping reports the value', (tester) async {
    String? got;
    await tester.pumpWidget(host('a', (v) => got = v));
    final deco = tester.widget<AnimatedContainer>(find.ancestor(of: find.text('All'), matching: find.byType(AnimatedContainer)).first).decoration as BoxDecoration;
    expect(deco.color, isNot(Colors.white));
    expect(tester.getSize(find.ancestor(of: find.text('All'), matching: find.byType(AnimatedContainer)).first).height, 36);
    await tester.tap(find.text('Replied'));
    expect(got, 'c');
  });

  testWidgets('exposes selected state to semantics', (tester) async {
    final h = tester.ensureSemantics();
    await tester.pumpWidget(host('b', (_) {}));
    final d = tester.getSemantics(find.text('Unanswered'));
    expect(d.label, 'Unanswered');
    expect(d.flagsCollection.isSelected, Tristate.isTrue);
    expect(d.flagsCollection.isChecked, CheckedState.isTrue);
    expect(d.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
    expect(d.flagsCollection.isButton, isTrue);
    h.dispose();
  });

  testWidgets('scrolls sideways when it overflows', (tester) async {
    await tester.pumpWidget(host('a', (_) {}, width: 150));
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(-200, 0));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
