import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/reply_samples.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';
import 'package:revyne_app/features/google_reviews/reply_settings_sheet.dart';

Future<void> open(WidgetTester tester, Future<void> Function(ReplySettings) onSave, {ReplySettings initial = ReplySettings.none}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<bool>(
            context: context,
            isScrollControlled: true,
            builder: (_) => ReplySettingsSheet(initial: initial, businessName: 'Acme', onSave: onSave),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

String sample(ReplyGroup g, {ReplyLength len = ReplyLength.auto}) => categorySampleReply(category: null, group: g, businessName: 'Acme', length: len);

/// Moves the length slider to stop [i] (0 = Ultra short .. 3 = Long).
Future<void> setStop(WidgetTester tester, int i) async {
  await tester.ensureVisible(find.byType(Slider));
  tester.widget<Slider>(find.byType(Slider)).onChanged!(i.toDouble());
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String t) async {
  await tester.ensureVisible(find.text(t));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows groups, Automatic, slider stops, language chips and the default sample', (tester) async {
    await open(tester, (_) async {});
    for (final t in ['3–5 stars', '1–2 stars', 'Automatic', "Review's language", 'English', 'Hindi', 'More languages', 'Save settings', 'Cancel', 'SAMPLE REPLY']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    for (final t in ['Ultra short', 'Short', 'Medium', 'Long']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(find.text(sample(ReplyGroup.high)), findsOneWidget);
  });

  testWidgets('sample follows the slider and language', (tester) async {
    await open(tester, (_) async {});
    await tapText(tester, 'Automatic');
    await setStop(tester, 0);
    expect(find.text(sample(ReplyGroup.high, len: ReplyLength.ultraShort)), findsOneWidget);
    await setStop(tester, 3);
    expect(find.textContaining('We look forward to working with you again.'), findsOneWidget);
    await tapText(tester, 'More languages');
    await tapText(tester, 'Hinglish');
    expect(find.text('Hinglish'), findsOneWidget);
    expect(find.textContaining('Jaldi phir milte hain!'), findsOneWidget);
  });

  testWidgets('switching groups keeps unsaved edits per group and swaps the sample', (tester) async {
    await open(tester, (_) async {});
    await tapText(tester, 'Automatic');
    await setStop(tester, 1);
    await tapText(tester, '1–2 stars');
    expect(find.text(sample(ReplyGroup.low)), findsOneWidget);
    await tapText(tester, 'Hindi');
    await tapText(tester, '3–5 stars');
    expect(find.text(sample(ReplyGroup.high, len: ReplyLength.short)), findsOneWidget);
    await tapText(tester, '1–2 stars');
    expect(find.text(sampleReply(ReplyGroup.low, const GroupSettings(language: ReplyLanguage.hi), 'Acme')), findsOneWidget);
  });

  testWidgets('Automatic disables the slider and turning it off restores Medium', (tester) async {
    await open(tester, (_) async {}, initial: const ReplySettings(high: GroupSettings(length: ReplyLength.long)));
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNotNull);
    await tapText(tester, 'Automatic');
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    await tapText(tester, 'Automatic');
    expect(tester.widget<Slider>(find.byType(Slider)).value, 2);
  });

  testWidgets('slider stops save the exact stored values', (tester) async {
    const wires = ['ultra_short', 'short', 'medium', 'long'];
    for (var i = 0; i < 4; i++) {
      ReplySettings? saved;
      await open(tester, (s) async => saved = s, initial: const ReplySettings(high: GroupSettings(length: ReplyLength.long)));
      await setStop(tester, i);
      await tapText(tester, 'Save settings');
      expect(saved!.toJson(), {'high': {'length': wires[i]}}, reason: 'stop $i');
    }
  });

  testWidgets('Save passes the settings, which serialise to only non-default values, and closes', (tester) async {
    ReplySettings? saved;
    await open(tester, (s) async => saved = s);
    await tapText(tester, 'Automatic');
    await tapText(tester, '1–2 stars');
    await tapText(tester, 'Hindi');
    await tapText(tester, 'Save settings');
    expect(saved!.toJson(), {'high': {'length': 'medium'}, 'low': {'language': 'hi'}});
    expect(find.text('Save settings'), findsNothing);
  });

  testWidgets('starts from the stored settings', (tester) async {
    await open(tester, (_) async {}, initial: const ReplySettings(high: GroupSettings(length: ReplyLength.long, language: ReplyLanguage.hinglish)));
    expect(find.text(sampleReply(ReplyGroup.high, const GroupSettings(length: ReplyLength.long, language: ReplyLanguage.hinglish), 'Acme')), findsOneWidget);
    expect(find.text('Hinglish'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).value, 3);
  });

  testWidgets('failed save keeps the sheet open with the exact message and no crash', (tester) async {
    var calls = 0;
    await open(tester, (_) async {
      calls++;
      throw Exception('column reply_settings does not exist');
    });
    await tapText(tester, 'Automatic');
    await tapText(tester, 'Save settings');
    expect(calls, 1);
    expect(find.text('Could not save. Check your connection and try again.'), findsOneWidget);
    expect(find.text('Save settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows a spinner while saving', (tester) async {
    var done = false;
    await open(tester, (_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      done = true;
    });
    await tester.ensureVisible(find.text('Save settings'));
    await tester.tap(find.text('Save settings'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(done, isTrue);
  });

  testWidgets('Cancel discards without saving', (tester) async {
    var calls = 0;
    await open(tester, (_) async => calls++);
    await tapText(tester, 'Automatic');
    await tapText(tester, 'Cancel');
    expect(calls, 0);
    expect(find.text('Save settings'), findsNothing);
  });

  testWidgets('a new language shows its own chip, saves its wire value and notes the English sample', (tester) async {
    ReplySettings? saved;
    await open(tester, (s) async => saved = s);
    expect(find.textContaining('Sample shown in English'), findsNothing);
    await tapText(tester, 'More languages');
    await tester.enterText(find.byType(TextField), 'Mara');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marathi (मराठी)'));
    await tester.pumpAndSettle();
    expect(find.text('Marathi (मराठी)'), findsOneWidget);
    expect(find.text('Sample shown in English. Real replies are written in Marathi.'), findsOneWidget);
    await tapText(tester, 'English');
    expect(find.textContaining('Sample shown in English'), findsNothing);
    await tapText(tester, 'Hindi');
    expect(find.textContaining('Sample shown in English'), findsNothing);
    await tapText(tester, 'More languages');
    await tester.enterText(find.byType(TextField), 'urdu');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Urdu (اردو)'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Save settings');
    expect(saved!.high.language, ReplyLanguage.ur);
    expect(saved!.toJson()['high'], {'language': 'ur'});
  });
}
