import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';

Widget host(Widget child, {double width = 360}) => MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: width, child: Align(alignment: Alignment.centerLeft, child: child)))),
    );

void main() {
  testWidgets('renders label and calls onPressed', (t) async {
    var n = 0;
    await t.pumpWidget(host(CardActionButton(label: 'Reply', onPressed: () => n++)));
    expect(find.text('Reply'), findsOneWidget);
    await t.tap(find.text('Reply'));
    expect(n, 1);
  });

  testWidgets('disabled does not call', (t) async {
    await t.pumpWidget(host(const CardActionButton(label: 'Reply', onPressed: null)));
    await t.tap(find.text('Reply'), warnIfMissed: false);
    expect(find.text('Reply'), findsOneWidget);
  });

  testWidgets('busy shows a spinner and does not call', (t) async {
    var n = 0;
    await t.pumpWidget(host(CardActionButton(label: 'Reply', busy: true, onPressed: () => n++)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Reply'), findsNothing);
    await t.tap(find.byType(CardActionButton), warnIfMissed: false);
    expect(n, 0);
  });

  testWidgets('tap target is at least 40 dp tall and 64 wide', (t) async {
    await t.pumpWidget(host(CardActionButton(label: 'Go', icon: Icons.edit, onPressed: () {})));
    final s = t.getSize(find.byType(CardActionButton));
    expect(s.height, greaterThanOrEqualTo(40));
    expect(s.width, greaterThanOrEqualTo(64));
  });

  testWidgets('exposes button semantics', (t) async {
    final h = t.ensureSemantics();
    await t.pumpWidget(host(CardActionButton(label: 'Reply', onPressed: () {})));
    expect(t.getSemantics(find.byType(CardActionButton)), matchesSemantics(label: 'Reply', isButton: true, isEnabled: true, hasEnabledState: true, hasTapAction: true));
    h.dispose();
  });

  testWidgets('long label in a narrow slot stays on one line without overflow', (t) async {
    await t.pumpWidget(host(
      SizedBox(width: 90, child: CardActionButton(label: 'A very long action label', onPressed: () {})),
    ));
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byType(CardActionButton)).height, lessThan(60));
  });

  AnimatedContainer face(WidgetTester t) => t.widget<AnimatedContainer>(find.descendant(of: find.byType(CardActionButton), matching: find.byType(AnimatedContainer)));

  testWidgets('pressed: bottom edge shrinks to 1.5 and the button moves 2 dp down; release restores', (t) async {
    var n = 0;
    await t.pumpWidget(host(CardActionButton(label: 'Reply', onPressed: () => n++)));
    expect((face(t).padding as EdgeInsets).bottom, 3.5);
    expect(face(t).transform!.getTranslation().y, 0);
    final g = await t.startGesture(t.getCenter(find.text('Reply')));
    await t.pump(const Duration(milliseconds: 150));
    expect((face(t).padding as EdgeInsets).bottom, 1.5);
    expect(face(t).transform!.getTranslation().y, 2);
    await g.up();
    await t.pump(const Duration(milliseconds: 150));
    expect((face(t).padding as EdgeInsets).bottom, 3.5);
    expect(face(t).transform!.getTranslation().y, 0);
    expect(n, 1);
  });

  testWidgets('disabled looks the same at 55 percent opacity and does not call', (t) async {
    await t.pumpWidget(host(const CardActionButton(label: 'Reply', onPressed: null)));
    final o = t.widget<Opacity>(find.descendant(of: find.byType(CardActionButton), matching: find.byType(Opacity)));
    expect(o.opacity, 0.55);
    final g = await t.startGesture(t.getCenter(find.text('Reply')));
    await t.pump(const Duration(milliseconds: 150));
    expect((face(t).padding as EdgeInsets).bottom, 3.5);
    await g.up();
  });

  testWidgets('enabled button is fully opaque', (t) async {
    await t.pumpWidget(host(CardActionButton(label: 'Reply', onPressed: () {})));
    expect(find.descendant(of: find.byType(CardActionButton), matching: find.byType(Opacity)), findsNothing);
  });
}
