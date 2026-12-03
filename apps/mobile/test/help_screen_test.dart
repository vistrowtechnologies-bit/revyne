import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/help_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
}

Future<void> pump(WidgetTester tester, Size size, {List<Uri>? sent}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [supabaseProvider.overrideWithValue(_Client())],
    child: MaterialApp(home: HelpScreen(launch: (u) async { sent?.add(u); return true; })),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('mailto encodes spaces, newlines, ampersands and non-ASCII', () {
    final u = buildSupportMailto(subject: 'Other', message: 'Hi & bye\nदुकान ₹5', appVersion: '1.0.0', email: 'a@b.in');
    final s = u.toString();
    expect(u.scheme, 'mailto');
    expect(u.path, helpSupportEmail);
    expect(s, isNot(contains(' ')));
    expect(s, isNot(contains('+')));
    expect(s, contains('subject=RevYne%20help%3A%20Other'));
    expect(u.queryParameters['body'], contains('Hi & bye\nदुकान ₹5'));
    expect(u.queryParameters['body'], contains('RevYne app 1.0.0'));
    expect(u.queryParameters['body'], contains('Signed in as: a@b.in'));
    expect(u.queryParameters['subject'], 'RevYne help: Other');
  });

  testWidgets('Send is disabled until a message is typed, then opens the mailto', (tester) async {
    final sent = <Uri>[];
    await pump(tester, const Size(360, 800), sent: sent);
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(sent, isEmpty);
    await tester.tap(find.text('Feature idea'));
    await tester.enterText(find.byKey(const Key('help-message')), 'Please add dark mode');
    await tester.pump();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(sent, hasLength(1));
    expect(sent.single.queryParameters['subject'], 'RevYne help: Feature idea');
    expect(sent.single.queryParameters['body'], contains('Please add dark mode'));
    expect(find.text('This opens your email app.'), findsOneWidget);
    expect(find.textContaining('Sales'), findsNothing);
  });

  testWidgets('subject chips select', (tester) async {
    await pump(tester, const Size(360, 800));
    ChoiceChip chip(String t) => tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, t));
    expect(chip('Something is not working').selected, isTrue);
    await tester.tap(find.text('Other'));
    await tester.pump();
    expect(chip('Other').selected, isTrue);
    expect(chip('Something is not working').selected, isFalse);
  });

  for (final size in const [Size(360, 800), Size(360, 640)]) {
    testWidgets('no overflow at ${size.width}x${size.height}', (tester) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text('Does RevYne post without asking me?'), 100, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Does RevYne post without asking me?'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no mail app (launchUrl throws): shows a message instead of crashing', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [supabaseProvider.overrideWithValue(_Client())],
      child: MaterialApp(home: HelpScreen(launch: (u) async => throw Exception('no activity found'))),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('help-message')), 'Hello');
    await tester.pump();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('No email app found. Write to hello@vistrow.com.'), findsOneWidget);
  });
}
