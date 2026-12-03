import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/get_reviews/get_reviews_screen.dart';

void main() {
  final business = Business.fromJson({
    'id': 'b',
    'owner_id': 'u',
    'name': 'Sharma Sweets',
    'public_slug': 'abc123def456',
  });
  final launched = <Uri>[];

  Future<void> pump(WidgetTester tester) async {
    launched.clear();
    await tester.pumpWidget(
      ProviderScope(child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WhatsAppRequestForm(
              business: business,
              launch: (u) async {
                launched.add(u);
                return true;
              },
            ),
          ),
        ),
      )),
    );
  }

  final phoneField = find.widgetWithText(TextField, 'Phone number');
  Finder prefix(String t) => find.text(t);

  Future<void> pick(WidgetTester tester, String search, String name) async {
    await tester.tap(find.byKey(const ValueKey('country-code-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search countries'),
      search,
    );
    await tester.pump();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('prefix button shows +91 by default and opens the picker', (
    tester,
  ) async {
    await pump(tester);
    expect(prefix('+91'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('country-code-button')));
    await tester.pumpAndSettle();
    expect(find.text('Country code'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget); // India is current
  });

  testWidgets('search by name and by dial code', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('country-code-button')));
    await tester.pumpAndSettle();
    final search = find.widgetWithText(TextField, 'Search countries');
    await tester.enterText(search, 'united');
    await tester.pump();
    expect(find.text('United Kingdom'), findsOneWidget);
    expect(find.text('United States'), findsOneWidget);
    expect(find.text('United Arab Emirates'), findsOneWidget);
    expect(find.text('India'), findsNothing);
    await tester.enterText(search, '44');
    await tester.pump();
    expect(find.text('United Kingdom'), findsOneWidget);
    expect(find.text('United States'), findsNothing);
  });

  testWidgets('India validation text and wa.me link as before', (tester) async {
    await pump(tester);
    await tester.enterText(phoneField, '12345');
    await tester.pump();
    expect(find.text('Enter a 10-digit India number.'), findsOneWidget);
    await tester.enterText(phoneField, '98765 43210');
    await tester.pump();
    expect(find.text('Enter a 10-digit India number.'), findsNothing);
    await tester.tap(find.text('Open in WhatsApp'));
    await tester.pumpAndSettle();
    expect(launched.single.host, 'wa.me');
    expect(launched.single.path, '/919876543210');
    expect(launched.single.queryParameters['text'], contains('Sharma Sweets'));
    expect(
      launched.single.queryParameters['text'],
      contains('/r/abc123def456'),
    );
    expect(tester.widget<TextField>(phoneField).controller!.text, isEmpty);
  });

  testWidgets(
    'picking a country changes prefix, validation text and wa.me target',
    (tester) async {
      await pump(tester);
      await pick(tester, 'united', 'United Arab Emirates');
      expect(prefix('+971'), findsOneWidget);
      await tester.enterText(phoneField, '12345');
      await tester.pump();
      expect(
        find.text('Enter a 8–9-digit United Arab Emirates number.'),
        findsOneWidget,
      );
      await tester.enterText(phoneField, '050 123 4567');
      await tester.pump();
      expect(
        find.text('Enter a 8–9-digit United Arab Emirates number.'),
        findsNothing,
      );
      await tester.tap(find.text('Open in WhatsApp'));
      await tester.pumpAndSettle();
      expect(launched.single.path, '/971501234567');
    },
  );

  testWidgets('button stays disabled for an invalid number', (tester) async {
    await pump(tester);
    await tester.enterText(phoneField, '123');
    await tester.pump();
    await tester.tap(find.text('Open in WhatsApp'));
    await tester.pump();
    expect(launched, isEmpty);
  });
}
