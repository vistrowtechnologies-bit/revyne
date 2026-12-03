import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/theme/tokens.dart';
import 'package:revyne_app/core/widgets/kit/kit.dart';
import 'package:revyne_app/core/widgets/ui.dart';

void main() {
  Widget host({int done = 2, int total = 5, FillUnit unit = FillUnit.filled, bool open = false, bool reduce = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: FillSection(icon: Icons.store, title: 'Business info', description: 'Name and hours', done: done, total: total, unit: unit, defaultOpen: open, child: const Text('BODY')),
          ),
        ),
      );

  Color pillBg(WidgetTester t) => (t.widget<Container>(find.descendant(of: find.byType(StatusPill), matching: find.byType(Container)).first).decoration as BoxDecoration).color!;

  testWidgets('shows counter and not complete colours', (tester) async {
    await tester.pumpWidget(host());
    expect(find.text('2/5 filled'), findsOneWidget);
    expect(find.text('Business info'), findsOneWidget);
    expect(find.text('Name and hours'), findsOneWidget);
    expect(pillBg(tester), isNot(AppColors.successSoft));
  });

  testWidgets('complete turns green; toggles say "on"', (tester) async {
    await tester.pumpWidget(host(done: 3, total: 3, unit: FillUnit.on));
    expect(find.text('3/3 on'), findsOneWidget);
    expect(pillBg(tester), AppColors.successSoft);
  });

  testWidgets('expands and collapses on tap', (tester) async {
    await tester.pumpWidget(host());
    expect(find.text('BODY'), findsNothing);
    await tester.tap(find.text('Business info'));
    await tester.pumpAndSettle();
    expect(find.text('BODY'), findsOneWidget);
    await tester.tap(find.text('Business info'));
    await tester.pumpAndSettle();
    expect(find.text('BODY'), findsNothing);
  });

  testWidgets('defaultOpen starts open', (tester) async {
    await tester.pumpWidget(host(open: true));
    expect(find.text('BODY'), findsOneWidget);
  });

  testWidgets('reduced motion gives zero duration', (tester) async {
    await tester.pumpWidget(host(reduce: true));
    expect(tester.widget<AnimatedSize>(find.byType(AnimatedSize)).duration, Duration.zero);
    await tester.pumpWidget(host());
    expect(tester.widget<AnimatedSize>(find.byType(AnimatedSize)).duration, AppMotion.panel);
  });
}
