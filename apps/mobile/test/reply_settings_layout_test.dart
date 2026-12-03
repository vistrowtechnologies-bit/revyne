import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_reviews/reply_settings.dart';
import 'package:revyne_app/features/google_reviews/reply_settings_sheet.dart';

void main() {
  testWidgets(
    'reply settings: Save stays pinned, no overflow at 360x800 and 360x640, text scale 1.0 and 1.3',
    (tester) async {
      for (final (h, scale) in [
        (800.0, 1.0),
        (800.0, 1.3),
        (640.0, 1.0),
        (640.0, 1.3),
      ]) {
        tester.view.physicalSize = Size(360, h);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ReplySettingsSheet(
                      initial: ReplySettings.none,
                      businessName: 'Acme',
                      onSave: (_) async {},
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final save = find.text('Save settings');
        expect(save, findsOneWidget);
        final box = tester.getRect(save);
        expect(box.bottom, lessThanOrEqualTo(h));
        expect(box.top, greaterThan(0));
        // Scrolling the content leaves the Save button where it was.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -300),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(save), box, reason: '$h x $scale');
        expect(tester.takeException(), isNull, reason: '$h x $scale');
      }
    },
  );
}
