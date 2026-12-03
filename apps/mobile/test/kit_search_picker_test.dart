import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/kit.dart';

void main() {
  const opts = [KitOption('in', 'India', hint: 'भारत'), KitOption('us', 'United States'), KitOption('uk', 'United Kingdom')];
  String? result = 'unset';

  Future<void> open(WidgetTester tester, {String? value}) async {
    result = 'unset';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showSearchPicker<String>(context, title: 'Country', options: opts, value: value),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows title, focused search, hint and check on current', (tester) async {
    await open(tester, value: 'us');
    expect(find.text('Country'), findsOneWidget);
    expect(find.text('भारत'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
  });

  testWidgets('filters by label and by native hint; shows No match', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'united');
    await tester.pump();
    expect(find.text('India'), findsNothing);
    expect(find.text('United States'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'भारत');
    await tester.pump();
    expect(find.text('India'), findsOneWidget);
    expect(find.text('United States'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No match for "zzz"'), findsOneWidget);
  });

  testWidgets('returns the picked item', (tester) async {
    await open(tester);
    await tester.tap(find.text('United Kingdom'));
    await tester.pumpAndSettle();
    expect(result, 'uk');
    expect(find.text('Country'), findsNothing);
  });

  testWidgets('close button returns null', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
