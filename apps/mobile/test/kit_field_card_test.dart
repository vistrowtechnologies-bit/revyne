import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/kit.dart';

void main() {
  Widget host(Widget w) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: w)));

  testWidgets('read-only until the pencil is pressed', (tester) async {
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: '12345', onSave: (_) async {})));
    expect(find.text('12345'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byTooltip('Edit Phone'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('empty value shows Not added yet in warning colours', (tester) async {
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: '', onSave: (_) async {})));
    expect(find.text('Not added yet'), findsOneWidget);
    expect(tester.widget<Text>(find.text('Not added yet')).style!.color, const Color(0xFF8A5A00));
  });

  testWidgets('cancel discards the draft', (tester) async {
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: 'a', onSave: (_) async => fail('no save'))));
    await tester.tap(find.byTooltip('Edit Phone'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('save calls onSave with spinner, then closes', (tester) async {
    final done = Completer<void>();
    String? saved;
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: 'a', onSave: (v) {
      saved = v;
      return done.future;
    })));
    await tester.tap(find.byTooltip('Edit Phone'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'bb');
    await tester.tap(find.byTooltip('Save'));
    await tester.pump();
    expect(saved, 'bb');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    done.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('save failure keeps the edit open and shows the message', (tester) async {
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: 'a', onSave: (_) async => throw Exception('Number is invalid'))));
    await tester.tap(find.byTooltip('Edit Phone'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'bb');
    await tester.tap(find.byTooltip('Save'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Number is invalid'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('unchanged draft closes without calling onSave', (tester) async {
    await tester.pumpWidget(host(FieldCard(icon: Icons.phone, label: 'Phone', value: 'a', onSave: (_) async => fail('no save'))));
    await tester.tap(find.byTooltip('Edit Phone'));
    await tester.pump();
    await tester.tap(find.byTooltip('Save'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('select variant shows the label, locked until edit, saves choice', (tester) async {
    String? saved;
    const opts = [KitOption('en', 'English'), KitOption('hi', 'Hindi')];
    await tester.pumpWidget(host(FieldCard(icon: Icons.language, label: 'Language', value: 'en', options: opts, onSave: (v) async => saved = v)));
    expect(find.text('English'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.tap(find.byTooltip('Edit Language'));
    await tester.pump();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hindi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(saved, 'hi');
  });
}
