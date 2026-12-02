import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/language_picker_sheet.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';

void main() {
  Future<void> open(WidgetTester tester, void Function(ReplyLanguage?) done) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () async => done(await showLanguagePicker(c, selected: ReplyLanguage.en)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('lists every supported reply language', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, (_) {});
    expect(ReplyLanguage.values.length, 14);
    expect(find.byType(ListTile), findsNWidgets(14));
    for (final l in ReplyLanguage.values) {
      expect(find.text(l.label), findsOneWidget, reason: l.label);
    }
  });

  testWidgets('search filters and shows an empty state', (tester) async {
    await open(tester, (_) {});
    await tester.enterText(find.byType(TextField), 'hin');
    await tester.pumpAndSettle();
    expect(find.text('Hindi'), findsOneWidget);
    expect(find.text('Hinglish'), findsOneWidget);
    expect(find.text('English'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No language found'), findsOneWidget);
  });

  testWidgets('tapping a language returns it and closes the sheet', (tester) async {
    ReplyLanguage? got;
    await open(tester, (l) => got = l);
    await tester.tap(find.text('Hinglish'));
    await tester.pumpAndSettle();
    expect(got, ReplyLanguage.hinglish);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('search matches English and native names', (tester) async {
    await open(tester, (_) {});
    await tester.enterText(find.byType(TextField), 'Mara');
    await tester.pumpAndSettle();
    expect(find.text('Marathi (मराठी)'), findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'मराठी');
    await tester.pumpAndSettle();
    expect(find.text('Marathi (मराठी)'), findsOneWidget);
  });

  testWidgets('picking a new language returns it and closes', (tester) async {
    ReplyLanguage? got;
    await open(tester, (l) => got = l);
    await tester.enterText(find.byType(TextField), 'tamil');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamil (தமிழ்)'));
    await tester.pumpAndSettle();
    expect(got, ReplyLanguage.ta);
    expect(find.byType(TextField), findsNothing);
  });
}
